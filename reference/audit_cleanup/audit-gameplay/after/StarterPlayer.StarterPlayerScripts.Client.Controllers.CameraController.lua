--!strict
--[[
	CameraController — the scriptable third-person camera (INKWAVE cameraRig.js rebuilt for Roblox):
	follow springs with velocity feed-forward, boom and pivot height per form, a soft 15-ray
	collision probe plus safety tests (the camera never clips through walls), Hor+ FOV from the
	FieldOfView setting (Roblox FieldOfView is vertical), look input with sensitivity/invert from
	InputController, visual recoil, trauma shake, FOV kicks, boom modifiers, death cam / overview /
	scripted modes with eased pose blends, the aim ray and aim point with bullet magnetism, and
	gamepad aim assist (friction + tracking, never snapping).
	(2026-10-11, user request: "Aim Assist to be actually working ... while u aimed and u are close to a enemy ... slowly
	follow ... not too op ... only for console and Mobile Players. PC-users cannot use this") The aim assist runs only on
	a gamepad or touch device with the AimAssist setting on (never mouse and keyboard), only while the player is aimed
	(AimSolver.isAimed: zoomed, firing, or a pad's right stick steering), and a slow capped pull toward the picked
	enemy (AimSolver.magnetism) joins the friction and tracking, in third and first person and while zoomed.
	(2026-10-11, user request) First person is Studio-only: outside Studio the camera stays third person whatever the
	saved CameraView (FirstPerson.allowedView, CameraConfig.FirstPerson.StudioOnly).
	(admin dashboard 2026-10-14, movement helper) Admin powers, both from server-written Player attributes and no-ops
	without them: AdminAutoAim gives mouse and keyboard the pad's aim assist at full strength whatever the AimAssist
	setting (AimSolver.deviceStrength / isAimed `admin`, PLAN D5); AdminSpectate (a UserId) makes the AdminSpectate
	child module follow that player's character with its own late render step (it overrides the lobby and match
	cameras while on and hands the camera back when cleared; GetDebugState().AdminSpectate).
	(2026-10-18, lobby camera; reference/lobby_camera/CHANGES.md, user: "Fix the camera movement within the lobby to match
	how the gameplay looks") The walkable lobby uses this Follow camera too: LobbyController.LobbyWalk sets the local
	lobby walker as the subject (SetSubject) and turns it with the match's look input (InputController:SetMenuLook).
	Instances tagged CameraConfig.Collision.PassTag never stop the camera or the crosshair (the plate's invisible edge
	wall). AddLook(yaw, pitch) adds a scripted turn to the next frame's look.
	(2026-11-03, lobby Roblox camera; reference/lobby_camera/roblox/CHANGES.md, user: "Fix the camera movement in the lobby,
	have it be a traditional Roblox movement") SetRobloxCamera(key, on): while any key is set and the mode is Scripted,
	this controller stops forcing Camera.CameraType to Scriptable, so the stock PlayerModule camera (CameraType Custom)
	can run the lobby (LobbyWalk style "Roblox"). Scripted still tracks the pose, so the blend back to Follow starts
	from it; every other mode forces Scriptable exactly as before.
	(2026-11-06, user bug: "Remove the 3rd person entirely from the gameplay, it'll now only be 1st person";
	reference/bugfix_2026-11-06/fp_only/CHANGES.md) With CameraConfig.FirstPerson.ForceInMatch every Follow camera (= every
	match: the lobby is Scripted or keeps its "Lobby" key) is first person whatever CameraView was saved
	(FirstPerson.allowedView), squid form and Super Jump flights included (FirstPerson.wanted; only
	ForcedThirdPersonKeys keep the third person: an emote while it plays, the lobby's key), the P key is off (ViewToggle.locked), and SetMode("Follow") cuts
	straight to the eyes (followEntered: the blend snaps to 1 and the eye starts on the body) instead of easing in from
	the third person. The death cam (Spectate) and the match-end show (Scripted) keep their own cameras.
	(2026-11-10, user: "add to the settings to allow the player to be able to switch from 1st person to 3rd person";
	reference/camera_view_setting/build/CHANGES.md) With CameraConfig.FirstPerson.MatchViewChoice the MatchView setting
	(SETTINGS > CONTROLS > CAMERA VIEW) picks the match view: 1ST PERSON (the default) keeps every rule above, 3RD PERSON
	plays the match in the third person (FirstPerson.allowedView). The P key stays off.
	(2026-11-11, user: "Raise the camera a little more" and "When the player wants to fire make it so that they can see the weapon of the gun")
	In that 3RD PERSON match view ThirdFrame frames the follow camera over the right shoulder with the player higher on
	screen (above the HUD's ability cards), and closer while Fire / Zoom is held so the gun shows (CameraConfig.MatchThird;
	Enabled = false = the plain follow camera). FollowRig takes its Shoulder / Lower / Boom.

	Public API (CONTRACTS §7)
		:GetCamera(): Camera
		:GetYawPitch(): (number, number)   aim in radians: yaw about +Y (positive = turn left), pitch
		                                    positive = up; forward = CFrame.fromOrientation(pitch, yaw, 0).LookVector,
		                                    ground forward = (-sin yaw, 0, -cos yaw), right = (cos yaw, 0, -sin yaw)
		:GetAimRay(): Ray                  from the rendered camera (recoil and shake included); unit
		                                    direction; origin moved along the view to be level with the
		                                    player (feet + 5.2), so nothing between camera and player blocks it
		:GetAimPoint(maxDistance, ignore?): (Vector3, RaycastResult?)
		                                    world hit or the maxDistance point; if a hostile body is under
		                                    the crosshair first, the point moves onto it (magnetism) and the
		                                    RaycastResult is nil. Characters are always ignored.
		:SetSubject(rootPart?)             nil = auto-follow LocalPlayer.Character.HumanoidRootPart
		:SetMode("Follow" | "Spectate" | "Overview" | "Scripted", instant?)   Scripted = another system writes the
		                                    camera; instant (additive, Chat 40) = a cut without the pose blend
		:SetSpectateTarget(position?, focus?)   death cam: the splat spot, the killer's root part (nil = orbit the
		                                    spot); a new target blends, only SetMode("Spectate") restarts the cam
		                                    (Chat 40: hold on the spot, then follow the killer from behind and
		                                    above looking where they look, collision like the gameplay camera)
		:SetFormProfile("Kid" | "Squid" | "Submerged")               Submerged = swimming or wall swimming
		:SetBoomModifier(key, delta?)      studs added to the boom (nil clears), e.g. charge -2.4 * charge
		:SetFovKick(key, degrees?)         INKWAVE kick units (vertical = x0.8); positive widens (smoothed
		                                    lambda 5), negative zooms (lambda 8), nil clears
		:AddRecoil(amount)                 INKWAVE units: blaster 0.012, roller flick 0.007, charger 0.005 + 0.013 * charge
		:AddRecoilKick(pitch, yaw?, omega?, fov?)  (2026-11-11, additive; first-person polish) a shot's kick by its peak:
		                                   radians up, radians to the right, the spring's rad/s, vertical degrees of
		                                   field-of-view punch (Shared/Weapons/Recoil; every gun, both views)
		:AddShake(amount, position?)       trauma 0..1, falloff with distance from the camera when positioned
	Additive
		:SetSubjectFeetOffset(offset?)     studs from the root centre down to the feet (nil = auto, see Subject)
		:SetFlightMode(active, landing?, duration?)   super-jump flight: firmer springs, +4.8 boom, +6 FOV,
		                                    swings toward `landing` and looks down during the descent
		:SetAimAssistRange(studs?)         the equipped weapon's effective range (nil = 48)
		:SetAimTargetProvider(provider?)   override the target list (default: replicated combatant records)
		:SetAimAssistDevice(device?)       (2026-10-11, Studio only; ignored in live games) the device the aim assist
		                                    acts for ("Gamepad" / "Touch"; nil = the active input device): playtests
		:GetCrosshairTarget(): number?     CombatantId under the crosshair this frame (HUD reticle)
		:GetMode(): Mode                   (Chat 40) the current mode (the death cam only takes / gives back Follow)
		:SetLookScale(key, scale?)         (2026-10-07) look input x the product of every key's scale (nil clears),
		                                    smoothed (CameraConfig.Zoom.LookSmoothing); "Zoom" while aiming down sights
		:GetZoomLookScale(kick): number    (2026-10-07) the look scale that keeps the crosshair's on-screen speed
		                                    under a FOV kick of `kick` (CameraConfig.Zoom.LookMatch)
		:GetFirstPersonBlend(): number    (2026-10-10, additive) 0 = third person .. 1 = first person: the CameraView
		                                    setting's eye blend (FirstPerson) in Follow mode, 0 in every other mode
		:GetFirstPersonStride(): (number, number)  (2026-10-11, additive) the first-person head bob's phase (radians)
		                                    and strength 0..1: the first-person gun's stride clock
		:GetLookScale(key): number?       (2026-10-10, additive) the scale set under `key` (SetLookScale), e.g. "Zoom"
		:AddLook(yaw, pitch?)             (2026-10-18, additive) radians (GetYawPitch convention) added to the next
		                                    frame's look input, as if the player had turned (the lobby's scripted Turn)
		:SetRobloxCamera(key, on?)        (2026-11-03, additive) while any key is set and the mode is Scripted, the
		                                    CameraType is left to its owner (the stock Roblox camera in the lobby)
		:SetCloseUp(key, center?, lower?) (2026-11-11, additive; weapon inspect in third person) a close-up framing of
		                                    the follow camera while `key` is set (nil center clears): center 0..1 brings
		                                    the lens back from over the shoulder (FollowRig Center), lower = studs the
		                                    pivot sits lower (kid form). The widest centre and the summed lower apply.
		                                    Bring the camera in with SetBoomModifier under the same key.
		:GetCloseUpRoom(key, boom, lower): number?  (2026-11-12, additive) the boom that close-up would settle on right
		                                    now if it asked for `boom` (its SetBoomModifier delta) and `lower`: the rig's
		                                    collision probe from that lowered pivot. nil outside the kid's follow camera.
		Rendered: Signal<(cframe: CFrame, dt: number)>   (2026-10-10, additive) after the camera was written each frame
		                                    (not in Scripted mode): CharacterVisualController places the first-person gun
		:GetDebugState(): { [string]: any }
	(2026-10-10, user request) First person: with SettingsController CameraView "First", the Follow camera eases
	from the third-person rig to the kid's eyes (FirstPerson; CameraConfig.FirstPerson), with a wider FOV, a lean
	into strafes and turns and a head bob (the user's reference video). Squid form, swimming,
	super-jump flights and the gun inspect keep the third person; CharacterVisualController hides the local
	puppet while GetFirstPersonBlend() >= CameraConfig.FirstPerson.HideAt.
	Studio only: CameraController.DevBridge (BindableFunction) :Invoke(unitName, method, ...) calls a
	public method of the live Camera/Input/Settings controllers from execute_luau (see installDevBridge).

	Automatic (callers do not push these): swim-speed boom and FOV while Submerged, take-off FOV
	kick, landing dip, grounded/fall detection (own ground probe), respawn snap and facing.
	Owner: Chat 02.
]]

local CollectionService = game:GetService("CollectionService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local Workspace = game:GetService("Workspace")

local AdminSpectate = require(script.AdminSpectate)
local AimSolver = require(script.AimSolver)
local AimTargets = require(script.AimTargets)
local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local CameraEffects = require(script.CameraEffects)
local CameraMath = require(script.CameraMath)
local FirstPerson = require(script.FirstPerson)
local FollowRig = require(script.FollowRig)
local ThirdFrame = require(script.ThirdFrame) -- (2026-11-11) the 3RD PERSON match view's framing
local ViewToggle = require(script.ViewToggle) -- (2026-11-03, FPS template port) the first / third person key
local InputController = require(script.Parent.InputController)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local Log = require(ReplicatedStorage.Shared.Utilities.Log)
local Maid = require(ReplicatedStorage.Shared.Utilities.Maid)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)
local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local PerfProbe = require(ReplicatedStorage.Shared.Diagnostics.PerfProbe)
local ModeRigs = require(script.ModeRigs)
local SettingsController = require(script.Parent.SettingsController)
local Signal = require(ReplicatedStorage.Shared.Utilities.Signal)
local Subject = require(script.Subject)

type Mode = "Follow" | "Spectate" | "Overview" | "Scripted"
type FormProfile = FollowRig.FormProfile
type AimTarget = AimSolver.AimTarget
type TargetProvider = () -> { AimTarget }

type Blend = {
	From: CFrame,
	FromFov: number,
	Time: number,
	Duration: number,
}

type Flight = {
	Active: boolean,
	From: Vector3,
	To: Vector3?,
	Duration: number,
	Time: number,
	Settle: number,
}

local RENDER_STEP_NAME = "InkwaveCamera"
local ROOT_PART_NAME = "HumanoidRootPart"
local MODES: { [string]: boolean } = { Follow = true, Spectate = true, Overview = true, Scripted = true }
local PROFILES: { [string]: boolean } = { Kid = true, Squid = true, Submerged = true }

local ASSIST = CameraConfig.AimAssist
local AIM = CameraConfig.Aim
local BLEND = CameraConfig.Blend
local COLLISION = CameraConfig.Collision
local FLIGHT = CameraConfig.Flight
local FOLLOW = CameraConfig.Follow
local FOV = CameraConfig.Fov
local PITCH = CameraConfig.Pitch
local ZOOM = CameraConfig.Zoom

local CameraController = {
	Name = "CameraController",
	Dependencies = { "InputController", "SettingsController" } :: { string },
	Rendered = Signal.new() :: any, -- (2026-10-10) (cframe, dt) after each written frame (the first-person gun)
}

local mode: Mode = "Follow"
-- (2026-11-03, lobby Roblox camera) SetRobloxCamera keys: in Scripted mode the CameraType is left alone while any is set
local robloxCameraKeys: { [string]: boolean } = {}
local profile: FormProfile = "Kid"
local explicitSubject: BasePart? = nil
local currentSubject: BasePart? = nil
local feetOffsetOverride: number? = nil
local hadSubject = false
local yaw = 0
local pitch = math.rad(PITCH.Initial)
local lastFeet: Vector3? = nil
local lastGrounded = true
local followRig = FollowRig.new()
local firstPerson = FirstPerson.new() -- (2026-10-10) the CameraView setting's eye blend
local thirdFrame = ThirdFrame.new() -- (2026-11-11) the 3RD PERSON match view's framing
-- (2026-11-06, ForceInMatch) SetMode("Follow") happened: the next stepFollow cuts straight to first person (true at
-- start: the session starts in Follow, e.g. a reserved match server's first spawn)
local followEntered = true
local lastFollow: FollowRig.FollowOutput? = nil
local boomModifiers: { [string]: number } = {}
local fovKicks: { [string]: number } = {}
-- (2026-11-11, weapon inspect in third person) SetCloseUp's framings by key: { the centre 0..1, studs lower }
local closeUps: { [string]: { number } } = {}
local fovKick = 0
local zoom = 0
local lookScales: { [string]: number } = {} -- (2026-10-07) SetLookScale
local lookScale = 1 -- their product, smoothed
local scriptedLook = Vector2.zero -- (2026-10-18) AddLook: radians (yaw, pitch) for the next frame's look
local recoil = CameraEffects.newRecoil()
local shake = CameraEffects.newShake()
local blend: Blend? = nil
local spectatePosition: Vector3? = nil
local spectateFocus: BasePart? = nil
local spectateState: ModeRigs.SpectateState? = nil
local overviewState: ModeRigs.OverviewState? = nil
local overviewCenter = Vector3.zero
local flight: Flight = { Active = false, From = Vector3.zero, To = nil, Duration = 0, Time = 0, Settle = math.huge }
local aimAssistRange = ASSIST.DefaultWeaponRange
local IS_STUDIO = RunService:IsStudio() -- (2026-10-11) first person and the assist device override are Studio-only
local ZOOM_LOOK_KEY = "Zoom" -- (2026-10-11) WeaponController's SetLookScale key while aiming down the sights
-- (admin dashboard 2026-10-14) the Auto Aim power's Player attribute (written by the server's AdminService.Powers)
local ADMIN_AUTO_AIM = ((Keys.PlayerAttributes :: any).AdminAutoAim or "AdminAutoAim") :: string
-- (2026-10-11) the aim assist's frame state (the steering grace, the Studio device override, debug values)
local assist = {
	DeviceOverride = nil :: string?,
	SteerTimer = 0,
	MouseLook = false, -- (audit 2026-11-13, cg#51) this frame's look came (partly) from the mouse
	Device = "KeyboardMouse",
	Strength = 0,
	Aimed = false,
	Target = nil :: number?,
	Pull = Vector2.zero, -- radians/s of pull last frame (yaw, pitch)
	Admin = false, -- (admin dashboard 2026-10-14) the Auto Aim power was on last frame
}
local targetProvider: TargetProvider? = nil
local providerFailed = false
local assistMemory = AimSolver.newMemory()
local targets: { AimTarget } = {}
local targetsFrame = -1
local frameIndex = 0
local renderedCFrame = CFrame.identity
local renderedFov = 70
local crosshairTarget: number? = nil
local cameraParams = RaycastParams.new()
local aimParams = RaycastParams.new()
local excluded: { Instance } = {}
local exclusionTimer = 0
local exclusionDirty = true

local followInput: FollowRig.FollowInput = {
	Feet = Vector3.zero,
	Anchor = Vector3.zero,
	Velocity = Vector3.zero,
	Grounded = true,
	Profile = "Kid",
	Flight = false,
	Yaw = 0,
	Pitch = 0,
	RecoilKick = 0,
	BoomDelta = 0,
	Shoulder = 0, -- (2026-11-11) ThirdFrame
	Lower = 0,
	Center = 0, -- (2026-11-11) SetCloseUp
}
-- (2026-11-11, first-person polish) the recoil's side kick for the follow rig (radians, + = right; FollowRig may ignore it)
rawset(followInput :: any, "RecoilYaw", 0)

local log = Log.new("CameraController")
-- The controller lives for the whole client session; the maid owns what it binds and creates.
local maid = Maid.new()

-- Chat 06B: the camera probe and the aim ray pass through grates and rails (INKWAVE skips grates),
-- through the query-only GratePass collision group once the server has registered it.
local GRATE_PASS = Keys.CollisionGroups.GratePass
local gratePassApplied = false

local function applyGratePass(params: RaycastParams): boolean
	if CharacterRig.IsGroupRegistered(GRATE_PASS) then
		params.CollisionGroup = GRATE_PASS
		return true
	end
	return false
end

local function configureParams(params: RaycastParams)
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	-- Only solid geometry stops the camera and the crosshair (not triggers, FX or decorations).
	params.RespectCanCollide = true
	applyGratePass(params)
end

local function wrapAngle(angle: number): number
	return (angle + math.pi) % (2 * math.pi) - math.pi
end

-- Characters (players' and bots') never collide with the camera or the crosshair ray.
local function refreshExclusions(dt: number)
	exclusionTimer -= dt
	if exclusionTimer > 0 and not exclusionDirty then
		return
	end
	exclusionTimer = COLLISION.ExclusionRefreshInterval
	exclusionDirty = false
	if not gratePassApplied then
		gratePassApplied = applyGratePass(cameraParams) and applyGratePass(aimParams)
	end
	local list: { Instance } = {}
	for _, player in Players:GetPlayers() do
		local character = player.Character
		if character ~= nil then
			table.insert(list, character)
		end
	end
	local bots = Workspace:FindFirstChild(Keys.Instances.BotCharacters)
	if bots ~= nil then
		table.insert(list, bots)
	end
	local subjectModel = if currentSubject ~= nil then currentSubject.Parent else nil
	if subjectModel ~= nil and subjectModel ~= Workspace and table.find(list, subjectModel) == nil then
		table.insert(list, subjectModel)
	end
	-- (2026-10-18, lobby camera) tagged pass-through geometry (the lobby plate's invisible edge wall)
	for _, item in CollectionService:GetTagged(COLLISION.PassTag) do
		if item:IsDescendantOf(Workspace) then
			table.insert(list, item)
		end
	end
	excluded = list
	cameraParams.FilterDescendantsInstances = list
	aimParams.FilterDescendantsInstances = list
end

local function cast(origin: Vector3, direction: Vector3): (number?, Vector3?)
	local result = Workspace:Raycast(origin, direction, cameraParams)
	if result ~= nil then
		return result.Distance, result.Normal
	end
	return nil, nil
end

local function lineOfSight(from: Vector3, to: Vector3): boolean
	return Workspace:Raycast(from, to - from, aimParams) == nil
end

-- (2026-11-11) Fire or Zoom held (any device): the 3RD PERSON match view's fire framing (ThirdFrame)
local function firingHeld(): boolean
	local okFire, fire = pcall(InputController.IsDown, InputController, "Fire")
	if okFire and fire == true then
		return true
	end
	local okZoom, aim = pcall(InputController.IsDown, InputController, "Zoom")
	return okZoom and aim == true
end

-- (2026-11-11, weapon inspect in third person) SetCloseUp: the widest centre (0..1) and the summed lower (studs)
local function closeUpFraming(): (number, number)
	local center, lower = 0, 0
	for _, framing in closeUps do
		center = math.max(center, framing[1])
		lower += framing[2]
	end
	return math.min(center, 1), lower
end

-- (2026-11-11, third-person polish; reference/tps_polish/CHANGES.md) The VIEW MOTION setting's factor for the follow
-- rig's own extras (FollowRig Motion: the strafe look-ahead, the landing dip): the cached number the first-person view
-- uses (CharacterVisualController/ViewMotion, the first-person polish build). 1 while that module or the setting is
-- missing.
local function viewMotion(): number
	local ok, scale = pcall(function(): any
		return (require(script.Parent.CharacterVisualController.ViewMotion) :: any).scale()
	end)
	return if ok and type(scale) == "number" and scale == scale then math.clamp(scale, 0, 1) else 1
end
local function sumBoomModifiers(): number
	local total = 0
	for _, delta in boomModifiers do
		total += delta
	end
	return total
end

-- External kicks: positive ones widen (kick channel), negative ones zoom (zoom channel).
local function externalKicks(): (number, number)
	local widen, narrow = 0, 0
	for _, degrees in fovKicks do
		if degrees > 0 then
			widen += degrees
		else
			narrow -= degrees
		end
	end
	return widen, narrow
end

local function autoSubject(): BasePart?
	local player = Players.LocalPlayer
	local character = if player ~= nil then player.Character else nil
	if character == nil then
		return nil
	end
	local root = character:FindFirstChild(ROOT_PART_NAME)
	if root ~= nil and root:IsA("BasePart") then
		return root
	end
	return nil
end

local function onNewSubject(root: BasePart)
	local look = root.CFrame.LookVector
	yaw = CameraMath.yawPitchFromDirection(Vector3.new(look.X, 0, look.Z))
	pitch = math.rad(if hadSubject then PITCH.Respawn else PITCH.Initial)
	hadSubject = true
	followRig:Reset()
	FirstPerson.reset(firstPerson)
	AimSolver.updateMemory(assistMemory, nil, 0)
end

local function resolveSubject(): BasePart?
	local root: BasePart? = explicitSubject
	if root ~= nil and not root:IsDescendantOf(Workspace) then
		root = nil
	end
	if root == nil then
		root = autoSubject()
	end
	if root ~= nil and not root:IsDescendantOf(Workspace) then
		root = nil
	end
	if root ~= currentSubject then
		currentSubject = root
		exclusionDirty = true
		lastFeet = nil
		if root ~= nil then
			onNewSubject(root)
		end
	end
	return root
end

-- The camera's own ground probe: a short spherecast under the subject (works for any controller).
local function probeGrounded(root: BasePart, feet: Vector3): boolean
	local center = root.Position
	local height = center.Y - feet.Y
	if height <= 0 then
		return false
	end
	local radius = math.min(FOLLOW.GroundProbeRadius, height * 0.8)
	local distance = height - radius + FOLLOW.GroundProbeTolerance
	return Workspace:Spherecast(center, radius, Vector3.new(0, -distance, 0), cameraParams) ~= nil
end

-- (audit 2026-11-13, Round 4, cg#50) The velocity of an anchored (scripted) subject from two feet positions: over the
-- clamped step `dt` as before; with the switch "RawFrameVelocity" on this module (unset = off, today's) over the raw
-- frame time, so a frame longer than FOLLOW.MaxFrameDt (a hitch) no longer reads up to 5x too fast. Pure (specs).
local function kinematicVelocity(previous: Vector3?, feet: Vector3, dt: number, frameDt: number?, raw: boolean): Vector3
	local span = if raw and frameDt ~= nil then frameDt else dt
	if previous ~= nil and span > 0 then
		return (feet - previous) / span
	end
	return Vector3.zero
end
CameraController._kinematicVelocity = kinematicVelocity -- specs

local function subjectVelocity(root: BasePart, feet: Vector3, dt: number, frameDt: number?): Vector3
	if not root.Anchored then
		return root.AssemblyLinearVelocity
	end
	-- Kinematic motion (scripted flights) has no assembly velocity: use the frame difference.
	return kinematicVelocity(lastFeet, feet, dt, frameDt, script:GetAttribute("RawFrameVelocity") == true)
end

-- (2026-10-11, user request: "only for console and Mobile Players. PC-users cannot use this") The device the aim
-- assist acts for: the active input device, or in Studio the SetAimAssistDevice override (playtests with a mouse).
local function assistDevice(): string
	local override = assist.DeviceOverride
	if override ~= nil and IS_STUDIO then
		return override
	end
	return InputController:GetDevice()
end

-- This frame's target list (built at most once per frame).
local function getTargets(): { AimTarget }
	if targetsFrame == frameIndex then
		return targets
	end
	targetsFrame = frameIndex
	local provider = targetProvider
	if provider == nil then
		return AimTargets.collect(targets)
	end
	table.clear(targets)
	local ok, result = pcall(provider)
	if ok and type(result) == "table" then
		for _, target in result do
			table.insert(targets, target)
		end
	elseif not providerFailed then
		providerFailed = true
		log:Warn("aim target provider failed: %s", tostring(result))
	end
	return targets
end

local function stepFlight(dt: number)
	if flight.Active then
		flight.Time += dt
		local landing = flight.To
		if landing ~= nil then
			local dx, dz = landing.X - flight.From.X, landing.Z - flight.From.Z
			if dx * dx + dz * dz > FLIGHT.MinTurnDistance * FLIGHT.MinTurnDistance then
				yaw = MathUtil.dampAngle(yaw, math.atan2(-dx, -dz), FLIGHT.YawRate, dt)
			end
		end
		if flight.Duration > 0 then
			local progress = MathUtil.clamp(flight.Time / flight.Duration, 0, 1)
			local ramp = MathUtil.clamp((progress - FLIGHT.PitchRampStart) / FLIGHT.PitchRampLength, 0, 1)
			local target = MathUtil.lerp(math.rad(FLIGHT.PitchStart), math.rad(FLIGHT.PitchEnd), ramp)
			pitch = MathUtil.damp(pitch, target, FLIGHT.PitchRate, dt)
		end
	elseif flight.Settle < FLIGHT.LandSettleTime then
		flight.Settle += dt
		if pitch < math.rad(FLIGHT.LandPitchThreshold) then
			pitch = MathUtil.damp(pitch, math.rad(FLIGHT.LandPitch), FLIGHT.LandPitchRate, dt)
		end
	end
end

local function applyLook(dt: number, feet: Vector3, lookDelta: Vector2)
	-- Aim assist is chosen from last frame's rendered camera (as INKWAVE does).
	-- (2026-10-11, user request) Gamepad / touch only (AimSolver.deviceStrength: never mouse and keyboard, whatever the
	-- setting), only while aimed (AimSolver.isAimed), and a slow capped pull (AimSolver.magnetism) joins the friction
	-- and the tracking. It used to run whenever a pad / touch was active and had no pull at all: a still enemy next
	-- to the crosshair got no help (reference/aim_assist_settings/CHANGES.md).
	local device = assistDevice()
	-- (admin dashboard 2026-10-14, D5) the Auto Aim power: the pad's assist on mouse and keyboard too, whatever the setting
	local localPlayer = Players.LocalPlayer
	local adminAim = localPlayer ~= nil and localPlayer:GetAttribute(ADMIN_AUTO_AIM) == true
	local strength = AimSolver.deviceStrength(device, SettingsController:GetValue("AimAssist") == true, adminAim)
	-- (audit 2026-11-13, Round 4, cg#51) switch "NoPadAssistOnMouse" on this module (unset = off, today's): a frame whose
	-- look came from the mouse gets no pad assist (with a pad plugged in, slow mouse moves under the 2 px device switch
	-- kept it); the admin Auto Aim power keeps its assist on mouse and keyboard, as designed
	if assist.MouseLook and not adminAim and script:GetAttribute("NoPadAssistOnMouse") == true then
		strength = 0
	end
	if lookDelta.Magnitude > math.rad(ASSIST.SteerMinSpeed) * dt then
		assist.SteerTimer = ASSIST.SteerGrace
	else
		assist.SteerTimer = math.max(0, assist.SteerTimer - dt)
	end
	local aimed = strength > 0
		and AimSolver.isAimed(device, lookScales[ZOOM_LOOK_KEY] ~= nil, InputController:IsDown("Fire"), assist.SteerTimer > 0, adminAim)
	local effect: AimSolver.AssistEffect? = nil
	local pick: AimSolver.AssistPick? = nil
	if aimed then
		pick = AimSolver.pickAssistTarget(
			renderedCFrame.Position,
			renderedCFrame.LookVector,
			feet,
			getTargets(),
			aimAssistRange,
			lineOfSight
		)
		effect = AimSolver.updateMemory(assistMemory, pick, strength, dt)
	else
		AimSolver.updateMemory(assistMemory, nil, 0)
	end
	local delta = lookDelta * (AimSolver.friction(effect) * lookScale)
	yaw += delta.X
	pitch += delta.Y
	-- (2026-10-11) tracking engages while aimed (it was: any look, a move or fire)
	local trackYaw, trackPitch = AimSolver.tracking(effect, aimed)
	yaw += trackYaw
	pitch += trackPitch
	local pullYaw, pullPitch = AimSolver.magnetism(effect, pick, yaw, pitch, delta, dt)
	yaw += pullYaw
	pitch += pullPitch
	assist.Device = device
	assist.Strength = strength
	assist.Admin = adminAim
	assist.Aimed = aimed
	assist.Target = if pick ~= nil then pick.Target.Id else nil
	assist.Pull = if dt > 0 then Vector2.new(pullYaw, pullPitch) / dt else Vector2.zero
	stepFlight(dt)
	yaw = wrapAngle(yaw)
	pitch = MathUtil.clamp(pitch, math.rad(PITCH.Min), math.rad(PITCH.Max))
end

local function stepFollow(dt: number, root: BasePart, lookDelta: Vector2, recoilKick: number, frameDt: number?): (CFrame, Vector3)
	local feet = Subject.feetPosition(root, feetOffsetOverride)
	local velocity = subjectVelocity(root, feet, dt, frameDt) -- (audit 2026-11-13, cg#50) + the raw frame time
	lastGrounded = probeGrounded(root, feet)
	applyLook(dt, feet, lookDelta)

	followInput.Feet = feet
	followInput.Anchor = root.Position
	followInput.Velocity = velocity
	followInput.Grounded = lastGrounded
	followInput.Profile = profile
	followInput.Flight = flight.Active
	followInput.Yaw = yaw
	followInput.Pitch = pitch
	followInput.RecoilKick = recoilKick
	rawset(followInput :: any, "RecoilYaw", recoil.Yaw) -- (2026-11-11, first-person polish) the side kick, + = right
	followInput.BoomDelta = sumBoomModifiers()
	-- (2026-10-11, user request) first person is Studio-only: allowedView keeps live games in the third person
	-- (2026-11-10) while ForceInMatch, the MatchView setting picks first (default) or third person (MatchViewChoice)
	local view = FirstPerson.allowedView(SettingsController:GetValue("CameraView"), IS_STUDIO, nil, SettingsController:GetValue("MatchView"))
	-- (2026-11-11, user: "Raise the camera a little more" + see the gun when firing) the 3RD PERSON match view: over the
	-- right shoulder with the player higher on screen; closer while Fire / Zoom is held or zoomed in (ThirdFrame)
	local firing = zoom > 0.5 or firingHeld()
	local frame = ThirdFrame.step(thirdFrame, dt, view == FirstPerson.View.Third and FirstPerson.choice(), firing, os.clock(), profile)
	followInput.Shoulder = frame.Shoulder
	followInput.Lower = frame.Lower
	followInput.BoomDelta += frame.Boom
	-- (2026-11-11, weapon inspect in third person) a close-up (SetCloseUp): the lens back over the player, the pivot lower
	local closeCenter, closeLower = closeUpFraming()
	followInput.Center = closeCenter
	if closeLower ~= 0 and profile == "Kid" then
		followInput.Lower = frame.Lower + closeLower
	end
	followInput.Motion = viewMotion() -- (2026-11-11, third-person polish) the VIEW MOTION setting scales the rig's extras
	local output = followRig:Step(dt, followInput, cast)
	lastFollow = output
	lastFeet = feet

	local widen, narrow = externalKicks()
	-- (2026-11-11, first-person polish) in first person the swim's wider view holds across a gap between two patches of ink
	local autoKick = if firstPerson.Blend > 0 then FirstPerson.swimKick(firstPerson, dt, profile, output.AutoKick) else output.AutoKick
	fovKick = MathUtil.damp(fovKick, autoKick + widen, FOV.KickSmoothing, dt)
	zoom = MathUtil.damp(zoom, narrow, FOV.ZoomSmoothing, dt)

	-- (2026-10-10) First person: the rig keeps running (its springs stay warm for the way back) and the
	-- rendered pose eases from it to the eye. (`view`: allowedView above, before the rig step since 2026-11-11)
	local wanted = FirstPerson.wanted(view, profile, flight.Active, boomModifiers)
	-- (2026-11-06, ForceInMatch: matches are first person only) a deploy / respawn starts at the eyes: no ease in from
	-- the third person (the mode blend still eases from the previous camera to the eye)
	if followEntered then
		followEntered = false
		if wanted and FirstPerson.forced() then
			firstPerson.Blend = 1
		end
	end
	local first = FirstPerson.stepBlend(firstPerson, dt, wanted)
	if first <= 0 then
		FirstPerson.reset(firstPerson)
		return output.CFrame, output.Pivot
	end
	-- (2026-11-03, squid first person) the eye at the form's height (a squid's is low), no head bob for a squid
	-- (2026-11-11, first-person polish) stepHeight: a squid crossing patches of ink keeps a steady eye (it was
	-- eyeHeight(profile): a 0.7-stud pop at every gap); the recoil's side kick turns the view with its pitch kick
	local eye = FirstPerson.stepEye(firstPerson, dt, root.Position, feet, velocity, yaw, cast, FirstPerson.stepHeight(firstPerson, dt, profile))
	local feel = FirstPerson.stepFeel(firstPerson, dt, velocity, yaw, lastGrounded and FirstPerson.steps(profile)) -- (2026-10-10) lean + head bob
	return FirstPerson.compose(output.CFrame, eye, yaw - recoil.Yaw, pitch, recoilKick, first, feel), output.Pivot
end

-- (Chat 40) The death cam: the splat spot first, then the killer (spectateFocus) followed from behind and
-- above, or an orbit of the spot without one (ModeRigs).
local function stepSpectate(dt: number): (CFrame, Vector3)
	local spot = spectatePosition
	local part = spectateFocus
	local focus: ModeRigs.SpectateFocus? = nil
	if part ~= nil and part:IsDescendantOf(Workspace) then
		focus = {
			Feet = Subject.feetPosition(part, nil),
			Center = part.Position,
			Look = part.CFrame.LookVector,
		}
	end
	if spot == nil and focus ~= nil then
		spot = focus.Center
	end
	fovKick = MathUtil.damp(fovKick, FOV.SpectateKick, FOV.SpectateKickSmoothing, dt)
	zoom = MathUtil.damp(zoom, 0, FOV.SpectateZoomSmoothing, dt)
	if spot == nil then
		return renderedCFrame, renderedCFrame.Position -- nothing to watch: hold
	end
	local state = spectateState
	if state == nil then
		state = ModeRigs.newSpectate(renderedCFrame, spot)
		spectateState = state
	end
	local target = state :: ModeRigs.SpectateState
	local cframe = ModeRigs.stepSpectate(target, dt, spot, focus, cast, renderedCFrame)
	return cframe, target.Focus
end

local function findOverviewCenter(): Vector3
	local map = Workspace:FindFirstChild(Keys.Instances.ActiveMap)
	if map == nil then
		return Vector3.zero
	end
	for _, bounds in CollectionService:GetTagged(Keys.Tags.MapBounds) do
		if bounds:IsA("BasePart") and bounds:IsDescendantOf(map) then
			return bounds.Position - Vector3.yAxis * (bounds.Size.Y / 2)
		end
	end
	if map:IsA("Model") then
		return map:GetPivot().Position
	end
	return Vector3.zero
end

local function stepOverview(dt: number): (CFrame, Vector3)
	local state = overviewState
	if state == nil then
		state = ModeRigs.newOverview(renderedCFrame.Position)
		overviewState = state
	end
	fovKick = MathUtil.damp(fovKick, FOV.OverviewKick, FOV.OverviewKickSmoothing, dt)
	zoom = 0
	return ModeRigs.stepOverview(state :: ModeRigs.OverviewState, dt, overviewCenter, renderedCFrame), overviewCenter
end

local function updateCrosshair()
	crosshairTarget = nil
	if mode ~= "Follow" or currentSubject == nil then
		return
	end
	local candidates = getTargets()
	if #candidates == 0 then
		return
	end
	local forward = renderedCFrame.LookVector
	local start = AimSolver.aimStart(renderedCFrame.Position, forward, lastFeet)
	local result = Workspace:Raycast(start, forward * AIM.RayLength, aimParams)
	local distance = if result ~= nil then result.Distance else AIM.RayLength
	local target = AimSolver.findCrosshairTarget(start, forward, distance, candidates)
	crosshairTarget = if target ~= nil then target.Id else nil
end

local function onRenderStep(frameDt: number)
	local camera = Workspace.CurrentCamera
	if camera == nil then
		return
	end
	local dt = math.clamp(frameDt, 0, FOLLOW.MaxFrameDt)
	frameIndex += 1
	-- (2026-11-05, user: first person "a bit slow ... speed it up a little to match Rivals") first person turns faster:
	-- FirstPerson.lookScale(blend) (CameraConfig.FirstPerson.LookScale at full first person), in Follow only
	lookScales.FirstPerson = if mode == "Follow" then FirstPerson.lookScale(firstPerson.Blend) else nil
	local wantedLookScale = 1
	for _, scale in lookScales do
		wantedLookScale *= scale
	end
	lookScale = MathUtil.damp(lookScale, wantedLookScale, ZOOM.LookSmoothing, dt)
	-- (2026-11-03, lobby Roblox camera) Scripted with a SetRobloxCamera key: the stock camera may run (CameraType Custom)
	local robloxOwned = mode == "Scripted" and next(robloxCameraKeys) ~= nil
	if camera.CameraType ~= Enum.CameraType.Scriptable and not robloxOwned then
		camera.CameraType = Enum.CameraType.Scriptable
	end
	refreshExclusions(dt)
	local root = resolveSubject()
	local consumedLook, mouseLook = InputController:ConsumeLookDelta()
	assist.MouseLook = mouseLook == true -- (audit 2026-11-13, cg#51) for applyLook's NoPadAssistOnMouse switch
	local lookDelta = consumedLook + scriptedLook
	scriptedLook = Vector2.zero
	local recoilKick = CameraEffects.stepRecoil(recoil, dt)
	CameraEffects.stepShake(shake, dt)

	if mode == "Scripted" then
		-- Another system owns the pose; keep tracking it so aim and blends start from it.
		fovKick, zoom = 0, 0
		renderedCFrame = camera.CFrame
		renderedFov = camera.FieldOfView
		crosshairTarget = nil
		return
	end

	local cframe: CFrame
	local focusPoint: Vector3
	if mode == "Follow" then
		if root ~= nil then
			cframe, focusPoint = stepFollow(dt, root, lookDelta, recoilKick, frameDt)
		else
			cframe, focusPoint = renderedCFrame, renderedCFrame.Position -- no character yet: hold
		end
	elseif mode == "Spectate" then
		cframe, focusPoint = stepSpectate(dt)
	else
		cframe, focusPoint = stepOverview(dt)
	end

	local horizontalFov = SettingsController:GetValue("FieldOfView") :: number
	if mode == "Follow" then
		horizontalFov = FirstPerson.fov(horizontalFov, firstPerson.Blend) -- (2026-10-10) first person: wider
	end
	local fov = CameraMath.horizontalToVerticalFov(horizontalFov, FOV.ReferenceAspect)
		+ (fovKick - zoom) * FOV.KickToVertical
		+ recoil.Fov -- (2026-11-11, first-person polish) a heavy shot's punch (vertical degrees, already eased by stepRecoil)
	local activeBlend = blend
	if activeBlend ~= nil then
		activeBlend.Time += dt
		local k = CameraMath.easeInOutCubic(MathUtil.clamp(activeBlend.Time / activeBlend.Duration, 0, 1))
		cframe = activeBlend.From:Lerp(cframe, k)
		fov = MathUtil.lerp(activeBlend.FromFov, fov, k)
		if k >= 1 then
			blend = nil
		end
		-- A straight blend between two clear poses can still cut through a wall: keep the blended
		-- lens in front of any geometry as seen from this mode's focus point.
		local offset = cframe.Position - focusPoint
		local distance = offset.Magnitude
		if distance > 1e-3 then
			local hit = cast(focusPoint, offset)
			if hit ~= nil then
				local safe = focusPoint + offset * (math.max(0, hit - COLLISION.SafetyMargin) / distance)
				cframe = cframe.Rotation + safe
			end
		end
	end
	local shakeScale = SettingsController:GetValue("CameraShake") :: number
	cframe = CameraEffects.applyShake(cframe, shake.Time, CameraEffects.shakeIntensity(shake, shakeScale))
	fov = MathUtil.clamp(fov, FOV.MinVertical, FOV.MaxVertical)

	-- (audit 2026-11-12, client_gameplay#13) a pose that is not finite (a NaN root position poisons the follow rig's
	-- springs) never reaches the camera: last frame's pose stays, the rig and the eye start over (the new rig snaps to
	-- the subject once its position is finite again)
	if not (MathUtil.isFiniteVector3(cframe.Position) and MathUtil.isFiniteVector3(cframe.LookVector) and MathUtil.isFinite(fov)) then
		followRig = FollowRig.new()
		FirstPerson.reset(firstPerson)
		if not (MathUtil.isFinite(yaw) and MathUtil.isFinite(pitch)) then
			yaw, pitch = 0, math.rad(PITCH.Initial)
		end
		return
	end
	camera.CFrame = cframe
	camera.Focus = CFrame.new(focusPoint)
	if math.abs(camera.FieldOfView - fov) > 0.01 then
		camera.FieldOfView = fov
	end
	renderedCFrame = cframe
	renderedFov = fov
	updateCrosshair()
	CameraController.Rendered:Fire(cframe, dt)
end

local function checkKey(key: any, method: string)
	if type(key) ~= "string" or key == "" then
		error(string.format("CameraController:%s: key must be a non-empty string (got %s)", method, tostring(key)), 3)
	end
end

local function checkFinite(value: any, method: string, label: string)
	if not MathUtil.isFinite(value) then
		error(string.format("CameraController:%s: %s must be a finite number (got %s)", method, label, tostring(value)), 3)
	end
end

--[[
	Studio-only client test hook (never created in live games), the client counterpart of the
	server's ServerScriptService.Server.DevBridge: a BindableFunction named Keys.Instances.DevBridge
	under this ModuleScript (PlayerScripts.Client.Controllers.CameraController.DevBridge).
		:Invoke("Ping")                                   -> "pong"
		:Invoke(unitName, method, ...)                    calls a public (Capitalised) method of the LIVE
		                                                  CameraController, InputController or SettingsController
	Studio's execute_luau runs with its own module cache, so `require` there returns fresh, un-started
	copies; client playtest checks go through this bridge instead.
]]
local function installDevBridge()
	if not RunService:IsStudio() then
		return
	end
	local units: { [string]: any } = {
		CameraController = CameraController,
		InputController = InputController,
		SettingsController = SettingsController,
	}
	local bridge = Instance.new("BindableFunction")
	bridge.Name = Keys.Instances.DevBridge
	bridge.OnInvoke = function(unitName: any, method: any, ...: any): ...any
		if unitName == "Ping" then
			return "pong"
		end
		local unit = if type(unitName) == "string" then units[unitName] else nil
		if unit == nil or type(method) ~= "string" or string.match(method, "^%u") == nil then
			error(string.format("DevBridge: unknown target %s.%s", tostring(unitName), tostring(method)), 0)
		end
		local fn = unit[method]
		if type(fn) ~= "function" then
			error(string.format("DevBridge: %s.%s is not a method", unitName, method), 0)
		end
		return fn(unit, ...)
	end
	bridge.Parent = script
	maid:Add(bridge)
end

function CameraController:Init()
	configureParams(cameraParams)
	configureParams(aimParams)
end

function CameraController:Start()
	local camera = Workspace.CurrentCamera
	if camera ~= nil then
		camera.CameraType = Enum.CameraType.Scriptable
		renderedCFrame = camera.CFrame
		renderedFov = camera.FieldOfView
	end
	RunService:BindToRenderStep(RENDER_STEP_NAME, Enum.RenderPriority.Camera.Value + 1, PerfProbe.Wrap("CameraController", onRenderStep))
	maid:Add(function()
		RunService:UnbindFromRenderStep(RENDER_STEP_NAME)
	end)
	installDevBridge()
	-- (admin dashboard 2026-10-14) the spectate power's camera (AdminSpectate: its own late render step, idle until the
	-- server writes the AdminSpectate attribute)
	maid:Add(AdminSpectate.start({
		SetLookScale = function(scale: number?)
			CameraController:SetLookScale(AdminSpectate.Tuning.LookScaleKey, scale)
		end,
	}))
	-- (2026-11-03, FPS template port; user: "switch from 3rd person to 1st person shooting") KeyBinds "CameraView"
	-- (default P) flips the CameraView setting while playing; the camera eases between the views (FirstPerson)
	maid:Add(ViewToggle.start())
end

function CameraController:GetCamera(): Camera
	return Workspace.CurrentCamera :: Camera
end

function CameraController:GetYawPitch(): (number, number)
	return yaw, pitch
end

function CameraController:GetAimRay(): Ray
	local forward = renderedCFrame.LookVector
	return Ray.new(AimSolver.aimStart(renderedCFrame.Position, forward, lastFeet), forward)
end

function CameraController:GetAimPoint(maxDistance: number, ignore: { Instance }?): (Vector3, RaycastResult?)
	checkFinite(maxDistance, "GetAimPoint", "maxDistance")
	if maxDistance <= 0 then
		error("CameraController:GetAimPoint: maxDistance must be > 0", 2)
	end
	local params = aimParams
	if ignore ~= nil then
		if type(ignore) ~= "table" then
			error(string.format("CameraController:GetAimPoint: ignore must be an array of Instances (got %s)", typeof(ignore)), 2)
		end
		params = RaycastParams.new()
		configureParams(params)
		local list = table.clone(excluded)
		for _, instance in ignore do
			if typeof(instance) ~= "Instance" then
				error("CameraController:GetAimPoint: ignore must contain only Instances", 2)
			end
			table.insert(list, instance)
		end
		params.FilterDescendantsInstances = list
	end
	local forward = renderedCFrame.LookVector
	local start = AimSolver.aimStart(renderedCFrame.Position, forward, lastFeet)
	local result = Workspace:Raycast(start, forward * maxDistance, params)
	local distance = if result ~= nil then result.Distance else maxDistance
	local target, along = AimSolver.findCrosshairTarget(start, forward, distance, getTargets())
	if target ~= nil then
		return AimSolver.magnetize(start, forward, along, target), nil
	end
	return start + forward * distance, result
end

function CameraController:SetSubject(rootPart: BasePart?)
	if rootPart ~= nil and (typeof(rootPart) ~= "Instance" or not rootPart:IsA("BasePart")) then
		error(string.format("CameraController:SetSubject: expected a BasePart or nil (got %s)", typeof(rootPart)), 2)
	end
	explicitSubject = rootPart
end

function CameraController:SetSubjectFeetOffset(offset: number?)
	if offset ~= nil then
		checkFinite(offset, "SetSubjectFeetOffset", "offset")
	end
	feetOffsetOverride = offset
end

function CameraController:GetMode(): Mode
	return mode
end

-- `instant` (additive, Chat 40): no pose blend (a cut, e.g. under the respawn splatter's cover).
function CameraController:SetMode(newMode: Mode, instant: boolean?)
	if type(newMode) ~= "string" or not MODES[newMode] then
		error(string.format("CameraController:SetMode: unknown mode %s", tostring(newMode)), 2)
	end
	if instant ~= nil and type(instant) ~= "boolean" then
		error(string.format("CameraController:SetMode: instant must be a boolean or nil (got %s)", typeof(instant)), 2)
	end
	if newMode == mode then
		return
	end
	local previous = mode
	mode = newMode
	local duration = 0
	if newMode == "Spectate" then
		duration = BLEND.ToSpectate
		spectateState = nil
	elseif newMode == "Overview" then
		duration = BLEND.ToOverview
		overviewState = nil
		overviewCenter = findOverviewCenter()
	elseif newMode == "Follow" then
		duration = if previous == "Spectate"
			then BLEND.SpectateToFollow
			elseif previous == "Scripted" then BLEND.ScriptedToFollow
			else BLEND.OtherToFollow
		followRig:Reset()
		if instant == true then
			fovKick, zoom = 0, 0 -- a cut: no FOV drift after it either
		end
		-- (2026-11-06, ForceInMatch) the next stepFollow snaps to first person and the eye starts on the body
		if FirstPerson.forced() then
			followEntered = true
			FirstPerson.reset(firstPerson)
		end
	end
	if previous == "Spectate" then
		spectateState = nil
	end
	if duration > 0 and instant ~= true then
		local camera = Workspace.CurrentCamera
		blend = {
			From = if camera ~= nil then camera.CFrame else renderedCFrame,
			FromFov = if camera ~= nil then camera.FieldOfView else renderedFov,
			Time = 0,
			Duration = duration,
		}
	else
		blend = nil
	end
end

function CameraController:SetSpectateTarget(position: Vector3?, focus: BasePart?)
	if position ~= nil and not MathUtil.isFiniteVector3(position) then
		error(string.format("CameraController:SetSpectateTarget: position must be a finite Vector3 or nil (got %s)", tostring(position)), 2)
	end
	if focus ~= nil and (typeof(focus) ~= "Instance" or not focus:IsA("BasePart")) then
		error(string.format("CameraController:SetSpectateTarget: focus must be a BasePart or nil (got %s)", typeof(focus)), 2)
	end
	-- (Chat 40) a new target never restarts the death cam: the rig blends to it (SetMode restarts it)
	spectatePosition = position
	spectateFocus = focus
end

function CameraController:SetFormProfile(newProfile: FormProfile)
	if type(newProfile) ~= "string" or not PROFILES[newProfile] then
		error(string.format("CameraController:SetFormProfile: unknown profile %s", tostring(newProfile)), 2)
	end
	profile = newProfile
end

function CameraController:SetBoomModifier(key: string, delta: number?)
	checkKey(key, "SetBoomModifier")
	if delta == nil then
		boomModifiers[key] = nil
		return
	end
	checkFinite(delta, "SetBoomModifier", "delta")
	boomModifiers[key] = delta
end

function CameraController:SetFovKick(key: string, degrees: number?)
	checkKey(key, "SetFovKick")
	if degrees == nil then
		fovKicks[key] = nil
		return
	end
	checkFinite(degrees, "SetFovKick", "degrees")
	fovKicks[key] = degrees
end

-- (2026-11-11, additive; weapon inspect in third person) A close-up framing of the follow camera while `key` is set:
-- `center` 0..1 brings the lens back from over the shoulder (nil clears the key), `lower` studs lower the pivot (kid
-- form only). The boom is the caller's (SetBoomModifier).
function CameraController:SetCloseUp(key: string, center: number?, lower: number?)
	checkKey(key, "SetCloseUp")
	if center == nil then
		closeUps[key] = nil
		return
	end
	checkFinite(center, "SetCloseUp", "center")
	local drop = lower or 0
	checkFinite(drop, "SetCloseUp", "lower")
	local framing = closeUps[key]
	if framing == nil then
		closeUps[key] = { math.clamp(center, 0, 1), drop }
	else
		framing[1], framing[2] = math.clamp(center, 0, 1), drop
	end
end

-- (2026-11-12, additive; weapon inspect in third person; seen live: with a wall behind the player the close-up's lens
-- sat 1.8 studs from the head) The boom the close-up `key` would settle on right now if it asked for `boom` studs (its
-- SetBoomModifier delta at full) and `lower` studs (SetCloseUp): the follow rig's collision probe from that lowered
-- pivot, with last frame's frame (ThirdFrame, a lingering fire view) and everyone else's modifiers. The caller decides
-- what is too little. nil outside the kid's follow camera.
function CameraController:GetCloseUpRoom(key: string, boom: number, lower: number): number?
	checkKey(key, "GetCloseUpRoom")
	checkFinite(boom, "GetCloseUpRoom", "boom")
	checkFinite(lower, "GetCloseUpRoom", "lower")
	if mode ~= "Follow" or profile ~= "Kid" or lastFollow == nil then
		return nil
	end
	local framing = closeUps[key]
	local baseLower = (followInput.Lower or 0) - (if framing ~= nil then framing[2] else 0)
	local baseBoom = followInput.BoomDelta - (boomModifiers[key] or 0)
	return FollowRig.closeUpRoom(followInput, baseLower + lower, FollowRig.profileBoom(profile) + baseBoom + boom, cast)
end

-- (2026-10-07, additive) Look input x `scale` while `key` is set (nil clears it); every key's scale multiplies.
function CameraController:SetLookScale(key: string, scale: number?)
	checkKey(key, "SetLookScale")
	if scale == nil then
		lookScales[key] = nil
		return
	end
	checkFinite(scale, "SetLookScale", "scale")
	lookScales[key] = math.max(scale, 0)
end

-- (2026-10-07, additive) The look scale that keeps the crosshair's on-screen speed under a FOV kick of `kick`
-- (INKWAVE kick units, < 0 zooms in) at the current FieldOfView setting.
function CameraController:GetZoomLookScale(kick: number): number
	checkFinite(kick, "GetZoomLookScale", "kick")
	local setting = SettingsController:GetValue("FieldOfView") :: number
	if mode == "Follow" then
		setting = FirstPerson.fov(setting, firstPerson.Blend) -- (2026-10-10) the wider first-person FOV
	end
	local base = CameraMath.horizontalToVerticalFov(setting, FOV.ReferenceAspect)
	local zoomed = MathUtil.clamp(base + kick * FOV.KickToVertical, FOV.MinVertical, FOV.MaxVertical)
	local ratio = math.tan(math.rad(zoomed) / 2) / math.tan(math.rad(base) / 2)
	return MathUtil.lerp(1, ratio, ZOOM.LookMatch)
end

function CameraController:AddRecoil(amount: number)
	checkFinite(amount, "AddRecoil", "amount")
	CameraEffects.addRecoil(recoil, amount)
end

-- (2026-11-11, additive; first-person polish: "Adding recoil to all the weapons") A shot's kick by its peak: `pitch`
-- radians up and `yaw` radians to the right (what one kick reaches from rest), `omega` the gun's spring (rad/s; nil =
-- CameraConfig.Recoil.Omega), `fov` vertical degrees of punch. It eases back by itself and the aim ray follows it, in
-- first and third person alike (Shared/Weapons/Recoil.shot gives the numbers; WeaponController.ShotRecoil calls this).
function CameraController:AddRecoilKick(pitch: number, yaw: number?, omega: number?, fov: number?)
	checkFinite(pitch, "AddRecoilKick", "pitch")
	if yaw ~= nil then
		checkFinite(yaw, "AddRecoilKick", "yaw")
	end
	if omega ~= nil then
		checkFinite(omega, "AddRecoilKick", "omega")
	end
	if fov ~= nil then
		checkFinite(fov, "AddRecoilKick", "fov")
	end
	CameraEffects.addKick(recoil, pitch, yaw, omega, fov)
end

function CameraController:AddShake(amount: number, position: Vector3?)
	checkFinite(amount, "AddShake", "amount")
	if position ~= nil and not MathUtil.isFiniteVector3(position) then
		error(string.format("CameraController:AddShake: position must be a finite Vector3 or nil (got %s)", tostring(position)), 2)
	end
	local distance = if position ~= nil then (position - renderedCFrame.Position).Magnitude else nil
	CameraEffects.addShake(shake, amount, distance)
end

function CameraController:SetFlightMode(active: boolean, landing: Vector3?, duration: number?)
	if type(active) ~= "boolean" then
		error(string.format("CameraController:SetFlightMode: active must be a boolean (got %s)", typeof(active)), 2)
	end
	if landing ~= nil and not MathUtil.isFiniteVector3(landing) then
		error("CameraController:SetFlightMode: landing must be a finite Vector3 or nil", 2)
	end
	if duration ~= nil then
		checkFinite(duration, "SetFlightMode", "duration")
	end
	if active then
		flight.Active = true
		flight.From = lastFeet or renderedCFrame.Position
		flight.To = landing
		flight.Duration = math.max(0, duration or 0)
		flight.Time = 0
	elseif flight.Active then
		flight.Active = false
		flight.Settle = 0
	end
end

function CameraController:SetAimAssistRange(range: number?)
	if range ~= nil then
		checkFinite(range, "SetAimAssistRange", "range")
	end
	aimAssistRange = if range ~= nil then math.max(0, range) else ASSIST.DefaultWeaponRange
end

-- (2026-10-11, Studio only: ignored in live games) The device the aim assist acts for ("Gamepad" / "Touch"; nil = the
-- active input device), so a Studio playtest with a mouse can feel the console / mobile assist (DevBridge).
function CameraController:SetAimAssistDevice(device: string?)
	if device ~= nil and device ~= "Gamepad" and device ~= "Touch" and device ~= "KeyboardMouse" then
		error(string.format("CameraController:SetAimAssistDevice: unknown device %s", tostring(device)), 2)
	end
	assist.DeviceOverride = if IS_STUDIO then device else nil
end

function CameraController:SetAimTargetProvider(provider: TargetProvider?)
	if provider ~= nil and type(provider) ~= "function" then
		error(string.format("CameraController:SetAimTargetProvider: provider must be a function or nil (got %s)", typeof(provider)), 2)
	end
	targetProvider = provider
	providerFailed = false
	targetsFrame = -1
end

function CameraController:GetCrosshairTarget(): number?
	return crosshairTarget
end

-- (2026-10-10, additive) The scale set under `key` (SetLookScale), nil when none ("Zoom" while aiming down sights).
function CameraController:GetLookScale(key: string): number?
	return lookScales[key]
end

-- (2026-10-18, additive; lobby camera) A scripted turn: `yaw` / `pitch` radians (GetYawPitch convention: + yaw turns
-- left, + pitch looks up) join the next frame's look input (LobbyWalk's Turn, a scripted drag).
function CameraController:AddLook(yawDelta: number, pitchDelta: number?)
	checkFinite(yawDelta, "AddLook", "yaw")
	if pitchDelta ~= nil then
		checkFinite(pitchDelta, "AddLook", "pitch")
	end
	scriptedLook += Vector2.new(yawDelta, pitchDelta or 0)
end

-- (2026-10-10, additive) 0 = third person .. 1 = first person (the CameraView setting's eye blend) in Follow mode;
-- 0 in the death cam, overview and scripted modes.
-- (2026-11-03, additive; lobby Roblox camera) While any `key` is set and the mode is Scripted, the camera's CameraType is
-- left to its owner (LobbyWalk's "Roblox" style sets Custom: the stock PlayerModule camera). Scripted still tracks the
-- pose so a later blend starts from it; every other mode forces Scriptable as before. nil / false clears the key.
function CameraController:SetRobloxCamera(key: string, on: boolean?)
	checkKey(key, "SetRobloxCamera")
	robloxCameraKeys[key] = if on == true then true else nil
end

function CameraController:GetFirstPersonBlend(): number
	return if mode == "Follow" then firstPerson.Blend else 0
end

-- (2026-10-11, additive; walk anim polish) The first-person head bob's stride clock: its phase (radians, half a cycle
-- per step) and strength (0..1). The first-person gun (ViewGun) steps on it, so its bob falls on the eye's steps.
function CameraController:GetFirstPersonStride(): (number, number)
	return firstPerson.Phase, firstPerson.Bob
end

function CameraController:GetDebugState(): { [string]: any }
	local follow = lastFollow
	local camera = Workspace.CurrentCamera
	return {
		Mode = mode,
		RobloxCamera = next(robloxCameraKeys) ~= nil, -- (2026-11-03) a SetRobloxCamera key is set
		Profile = profile,
		Subject = if currentSubject ~= nil then currentSubject:GetFullName() else nil,
		Yaw = yaw,
		Pitch = pitch,
		Grounded = lastGrounded,
		Boom = if follow ~= nil then follow.Boom else nil,
		WantBoom = if follow ~= nil then follow.WantBoom else nil,
		Hard = if follow ~= nil then follow.Hard else nil,
		Soft = if follow ~= nil then follow.Soft else nil,
		Floor = if follow ~= nil then follow.Floor else nil,
		Pivot = if follow ~= nil then follow.Pivot else nil,
		Lens = if follow ~= nil then follow.Lens else nil,
		CameraPosition = if camera ~= nil then camera.CFrame.Position else nil,
		FieldOfView = if camera ~= nil then camera.FieldOfView else nil,
		FovKick = fovKick,
		Zoom = zoom,
		CloseUp = followInput.Center, -- (2026-11-11) SetCloseUp: the centre and the lower applied last frame
		Lower = followInput.Lower,
		Shoulder = followInput.Shoulder,
		LookScale = lookScale, -- (2026-10-07)
		FirstPerson = firstPerson.Blend, -- (2026-10-10) 0 = third person .. 1 = first person
		Eye = if firstPerson.Blend > 0 then firstPerson.Eye else nil,
		-- (2026-11-11, first-person polish) the recoil's kick (radians: up, right; vertical degrees of punch) and the
		-- eye's height above the feet (stepHeight)
		RecoilPitch = recoil.Kick,
		RecoilYaw = recoil.Yaw,
		RecoilFov = recoil.Fov,
		EyeHeight = firstPerson.Height,
		Trauma = shake.Trauma,
		Blending = blend ~= nil,
		CrosshairTarget = crosshairTarget,
		-- (2026-10-11) the aim assist last frame: the device it acted for, its strength (0 = off: mouse and keyboard or
		-- the setting off), whether the player was aimed, the picked CombatantId and the pull in degrees/s
		AimAssist = {
			Device = assist.Device,
			Override = assist.DeviceOverride,
			Strength = assist.Strength,
			Aimed = assist.Aimed,
			Target = assist.Target,
			PullYaw = math.deg(assist.Pull.X),
			PullPitch = math.deg(assist.Pull.Y),
			Range = aimAssistRange,
			Admin = assist.Admin, -- (admin dashboard 2026-10-14) the Auto Aim power
		},
		AdminSpectate = AdminSpectate.inspect(), -- (admin dashboard 2026-10-14) nil before Start
		-- (Chat 40) the death cam
		Spectate = if spectateState ~= nil
			then {
				Kind = spectateState.Kind,
				Time = spectateState.Time,
				Focus = if spectateFocus ~= nil then spectateFocus:GetFullName() else nil,
				Spot = spectatePosition,
			}
			else nil,
	}
end

return CameraController
