--!strict
--[[
	LobbyWalk — the walkable lobby (2026-10-12, user: "Create a lobby for when a player loads into the game they will
	have a little base plate for them to walk around in"; a SHARED plate, the lobby menu staying on screen, plain
	walking / running / jumping). LobbyController's lobby view: the same interface as LobbyView (it replaces it in
	LobbyController and wraps it).

	* Walk mode (the server's plate is there: Workspace.<LobbyPlateConfig.FolderName>, attribute LobbyPlateReady):
	  every walker on the plate (LobbyPlateService: one per lobby player, the local one steered by this client) wears
	  that player's avatar as a CharacterVisualController display puppet (the local one holds the selected loadout's
	  primary, as on the pedestal); the puppets run, stop and jump from their walker's motion (PuppetAnimator reads
	  the anchor's speed; DisplayPuppet:SetState KidGround / KidAir). Other players have a name tag. The camera
	  follows the local walker (WalkCamera: drag with either mouse button / a finger on the open 3D area, the right
	  stick, the wheel), the lobby menu stays where it is.
	  Controls: WASD / arrows + Space, the gamepad's left stick + A (only while no menu button is selected: the stick
	  moves the menu selection then), touch: a thumbstick on the left of the screen + JUMP (WalkTouch).
	* The pedestal (no plate: LobbyPlateConfig.Enabled off, or not streamed in yet): LobbyView's shot exactly as before;
	  it switches to walking as soon as the plate is there (checked every PlateCheck s).
	View calls in walk mode: SetTurnEnabled = walking and camera input allowed (lobby screen, no menu over it, not
	deploying); SetAvatarVisible(false) = the editor / shop show their own preview: the local avatar steps out (far
	below) and stops; Suspend / Resume = the weapon showroom has the camera (no camera writes, no input); Turn(dx) =
	a scripted camera drag; Stop = the deploy (the walker goes on the server).
	The quest coin eruption (FXController LobbyAnchor) reads Workspace.InkLobbyStage.PedestalTop: walk mode keeps an
	invisible part of that name at the local avatar's feet, so the coins burst from the walking avatar.
	Titles (the titles build's TitleController reads LobbyView.current():GetAvatar() for the pedestal): GetAvatar() has the
	same shape here (the local walking puppet; the pedestal's in pedestal mode), LobbyWalk.current() is the running walk
	view and view:GetWalkers() lists every walker's { UserId, Local, Puppet, Root } (other players' titles). A player
	with a title (Player attribute TitleId, not nil / "") gets no name tag here: their title is their label.
	(2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) nor while the player's SHOW NAMETAGS is
	off (LobbyWalk.tagShown; SettingsController.Readers): turning it on / off shows / hides every tag at once.
	(admin dashboard 2026-10-14, movement helper) The admin Movement Speed / Super Jump powers (Player attributes AdminSpeed /
	AdminJump, Shared/Movement/AdminScale) also drive the local walker: walk speed x AdminSpeed, jump height x AdminJump
	(applyAdminScale, every steer; cosmetic, the walker is a display puppet). Without them the config values stand.
	(2026-10-18, lobby camera; reference/lobby_camera/CHANGES.md, user: "Fix the camera movement within the lobby to match
	how the gameplay looks"; then the same day: "a user doesnt have a gun equipped in the lobby ... just be free mouse
	allowing a user to be able to interact with all buttons") Camera style "Match" (the default): the lobby camera IS the
	match camera. CameraController follows the local walker in Follow mode (SetSubject(root), form "Kid", boom key
	"Lobby" = 0 keeps it third person), so height, distance, shoulder framing, the FieldOfView setting, the follow
	springs, the wall collision and the pitch limits are the match's. The mouse stays FREE (every lobby button works): a
	drag with either mouse button on the open 3D area turns it at the match's MouseSensitivity / InvertY
	(InputController:AddMouseLook), a finger's drag at TouchSensitivity (AddVirtualLook), the pad's right stick with the
	match's curve (InputController:SetMenuLook while camera input is allowed). No wheel zoom (the match has none).
	Every walker's puppet is Unarmed (no gun, arms swing; CharacterVisualController DisplayOptions.Unarmed); attribute
	LobbyGun = true gives the local avatar its loadout's primary again. Before this visit's walker exists the camera
	shows the match camera's first frame behind the spawn pad (padPose); once the walker goes (a deploy) it holds.
	The plate's invisible edge wall is tagged CameraConfig.Collision.PassTag (client only) so it never pushes the camera in.
	Rollback: attribute CameraStyle = "Orbit" on this ModuleScript (read at each walk start) = the 2026-10-12 orbit
	camera (WalkCamera: drag with either mouse button, wheel zoom, free cursor).
	(2026-11-03, lobby Roblox camera; reference/lobby_camera/roblox/CHANGES.md, user: "Fix the camera movement in the lobby,
	have it be a traditional Roblox movement") Camera style "Roblox" is now the default (Tuning.DefaultStyle; it replaces
	the 2026-10-18 match camera in the lobby, which stays one attribute away): the lobby hands the camera to Roblox's own
	PlayerModule camera. CameraType Custom with the local walker's Humanoid as CameraSubject, so the right mouse button
	drags to orbit (the cursor holds still meanwhile), the wheel / I / O zoom, the Left / Right arrows turn it,
	Classic / Follow follow the player's own Roblox camera setting (StarterPlayer UserChoice), touch drags orbit and
	pinches zoom, the pad's right stick orbits and R3 steps the zoom, and Roblox's occlusion pulls it in front of walls.
	CameraController stays Scripted (SetRobloxCamera: it stops forcing Scriptable) and InputController leaves the free
	mouse to the stock camera (SetRobloxMouse). The mouse stays FREE (the 2026-10-18 pick): the closest zoom is
	RobloxMinZoom (4 studs, above Roblox's first-person snap that would lock the mouse); the farthest is the player's
	own CameraMaxZoomDistance (StarterPlayer 128). FOV 70 (Roblox's default), focus on the kid's head (Humanoid
	CameraOffset). Under a menu, the editor / shop preview, the showroom or an admin spectate the frame holds
	(CameraType Scriptable: the stock camera takes no input) and carries on looking the same way after. The touch stick's
	zone sinks its finger so only the other fingers move the camera (WalkTouch:SetCameraSink). The match camera is
	unchanged: deploying hands it back with the same Scripted -> Follow blend. Walking stays camera-relative.
	Rollbacks: attribute CameraStyle = "Match" (the 2026-10-18 match camera) or "Orbit" (the 2026-10-12 orbit camera).
	Owner: lobby plate (2026-10-12; reference/lobby_plate/CHANGES.md).
]]

local CollectionService = game:GetService("CollectionService")
local GuiService = game:GetService("GuiService")
local Players = game:GetService("Players")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local RunService = game:GetService("RunService")
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local LobbyPlateConfig = require(ReplicatedStorage.Shared.Config.LobbyPlateConfig)
local AdminScale = require(ReplicatedStorage.Shared.Movement.AdminScale)

local LobbyView = require(script.Parent.LobbyView)
local WalkCamera = require(script.WalkCamera)
local WalkTouch = require(script.WalkTouch)

type Look = LobbyView.Look
type Deps = LobbyView.Deps
type View = LobbyView.View

local CONFIG = LobbyPlateConfig
local ID = CharacterState.Id

local LobbyWalk = {}

local currentView: any = nil
-- The view while it walks on the plate (nil in pedestal mode or off the lobby): titles over the walking avatars.
function LobbyWalk.current(): any
	return currentView
end

LobbyWalk.Tuning = table.freeze({
	RenderName = "InkwaveLobbyWalk",
	-- before CameraController / CharacterVisualController (Camera + 1): the puppets' anchors and the camera are set
	-- when they read them this frame
	Priority = Enum.RenderPriority.Camera.Value - 1,
	FolderName = "InkLobbyStage", -- client only: the name tags and the PedestalTop marker (FXController's LobbyAnchor)
	MarkerName = "PedestalTop",
	MarkerDrop = 0.04, -- the marker sits this far under the feet (LobbyView's PedestalTop: the coins' anchor + 3.2)
	HiddenDrop = 600, -- studs the local avatar moves down while a screen shows its own preview
	PlateCheck = 0.5, -- seconds between looks for the plate while the pedestal stands in
	GroundProbe = 0.9, -- studs below a remote walker's feet that still count as standing
	StickDeadzone = 0.2,
	TagFont = Enum.Font.FredokaOne,
	TagTextSize = 20,
	-- (2026-10-18, lobby camera)
	StyleAttribute = "CameraStyle", -- on this ModuleScript: "Orbit" = the 2026-10-12 orbit camera; else "Match"
	GunAttribute = "LobbyGun", -- on this ModuleScript: true = the local avatar holds its loadout's primary (2026-10-12)
	LookReason = "LobbyWalk", -- InputController:SetMenuLook reason
	CameraKey = "Lobby", -- CameraController boom key (0 studs; in CameraConfig.FirstPerson.ThirdPersonBoomKeys)
	WallsName = "Walls", -- the plate's invisible edge wall folder (LobbyPlateService.PlateBuilder.Folders.Walls)
	-- (2026-11-03, lobby Roblox camera)
	DefaultStyle = "Roblox", -- the style without a CameraStyle attribute ("Match" = 2026-10-18, "Orbit" = 2026-10-12)
	RobloxFov = 70, -- degrees (vertical): Roblox's default Camera.FieldOfView
	RobloxFocusHeight = 3.4, -- studs above the feet the stock camera looks at: the kid's head (centre measured 3.33)
	RobloxMinZoom = 4, -- studs: the closest zoom, above Roblox's 1-stud first-person snap (which locks the mouse)
	RobloxStartDistance = 12.5, -- studs: Roblox's default zoom (BaseCamera DEFAULT_DISTANCE) for a new walker's first frame
	RobloxStartPitch = math.rad(-14), -- a new walker's first frame looks this far down (then the player turns it)
	MinZoomAttribute = "RobloxMinZoom", -- optional number on this ModuleScript: the closest zoom (0.5 = Roblox's, first person)
	MaxZoomAttribute = "RobloxMaxZoom", -- optional number on this ModuleScript: the farthest zoom (unset = the player's own)
	SpectateAttribute = "AdminSpectate", -- Player attribute (CameraController.AdminSpectate): its camera has the lobby
	-- (2026-11-12, audit client_ui_lobby#2) a walker whose display puppet failed is tried again after PuppetRetry
	-- seconds, at most PuppetTries times (a new look or combatant tries at once); one warning per walker
	PuppetRetry = 2,
	PuppetTries = 5,
})

local T = LobbyWalk.Tuning
local DROP = CONFIG.Walker.RootSize.Y / 2 + CONFIG.Walker.HipHeight -- root centre to feet
-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) step()'s per-walker vectors and the puppet setter, made once (every
-- walker made them, and a closure, every frame): the same values, the same pcall
local FEET_DROP = Vector3.new(0, DROP, 0)
local PROBE_LIFT = Vector3.new(0, 0.5, 0)
local PROBE_DOWN = Vector3.new(0, -(0.5 + T.GroundProbe), 0)
local function setPuppetFrame(puppet: any, frame: CFrame)
	puppet:SetCFrame(frame)
end

export type CameraStyle = "Roblox" | "Match" | "Orbit"

-- (2026-10-18) The camera style an attribute value asks for: "Orbit" / "Match" (rollbacks), anything else the default.
-- (2026-11-03) The default is Tuning.DefaultStyle = "Roblox" (it was "Match").
function LobbyWalk.styleOf(value: any): CameraStyle
	if value == "Orbit" or value == "Match" or value == "Roblox" then
		return value
	end
	return T.DefaultStyle :: any
end

-- (2026-11-03, Roblox) How far above a Humanoid's root centre Roblox's camera looks before Humanoid.CameraOffset
-- (BaseCamera:GetSubjectPosition): R15 1.5 plus the root's extra half height with automatic scaling, 2 without; R6 1.5.
function LobbyWalk.stockFocusLift(rigType: Enum.HumanoidRigType, autoScale: boolean, rootHeight: number): number
	if rigType == Enum.HumanoidRigType.R15 then
		return if autoScale then 1.5 + (rootHeight / 2 - 1) else 2
	end
	return 1.5
end

-- (2026-11-03, Roblox) The Humanoid.CameraOffset that moves Roblox's camera focus to `focusHeight` above the feet of a
-- walker whose root centre is `drop` above them and whose stock focus is `lift` above the root centre.
function LobbyWalk.robloxOffset(lift: number, drop: number, focusHeight: number): Vector3
	return Vector3.new(0, focusHeight - drop - lift, 0)
end

-- (2026-11-03, Roblox) The stock camera's first frame for a kid standing at `feet` facing `yaw`: `distance` studs back
-- from its focus (RobloxFocusHeight over the feet), looking down `pitch` (radians, < 0 = down). Roblox's camera keeps
-- that direction once it runs.
function LobbyWalk.robloxPose(feet: Vector3, yaw: number, distance: number, pitch: number): CFrame
	local aim = CFrame.fromOrientation(pitch, yaw, 0)
	local focus = feet + Vector3.yAxis * T.RobloxFocusHeight
	return CFrame.new(focus - aim.LookVector * distance) * aim
end

-- (2026-11-03, Roblox) The lobby's zoom range from the attributes: the closest is RobloxMinZoom unless a number says
-- otherwise (never under Roblox's 0.5), the farthest is `playerMax` (the player's own) unless a number says otherwise
-- (never under the closest).
function LobbyWalk.zoomRange(minValue: any, maxValue: any, playerMax: number): (number, number)
	local low = if type(minValue) == "number" and minValue == minValue then minValue else T.RobloxMinZoom
	low = math.max(0.5, low)
	local high = if type(maxValue) == "number" and maxValue == maxValue then maxValue else playerMax
	return low, math.max(low, high)
end

-- (2026-10-18) The match camera's first frame for a kid standing at `feet` facing `yaw` (FollowRig at rest: the pivot
-- Pivot.KidHeight over the feet, the lens Boom.Kid behind it along the aim and LensLift up, looking along the aim at
-- Pitch.Initial): the lobby shows it before the walker is there, so the follow starts without a jump.
function LobbyWalk.padPose(feet: Vector3, yaw: number): CFrame
	local aim = CFrame.fromOrientation(math.rad(CameraConfig.Pitch.Initial), yaw, 0)
	local pivot = feet + Vector3.yAxis * CameraConfig.Pivot.KidHeight
	local lens = pivot - aim.LookVector * CameraConfig.Boom.Kid + Vector3.yAxis * CameraConfig.Pivot.LensLift
	return CFrame.new(lens) * aim
end

-- (admin dashboard 2026-10-14) The local walker's walk speed x AdminSpeed and jump height x AdminJump (AdminScale: nil =
-- the config value). Writes only on a change.
function LobbyWalk.applyAdminScale(humanoid: Humanoid, player: Player?)
	local speed, jump = AdminScale.forPlayer(player)
	local walk = CONFIG.Walker.WalkSpeed * (speed or 1)
	if math.abs(humanoid.WalkSpeed - walk) > 1e-3 then
		humanoid.WalkSpeed = walk
	end
	local height = CONFIG.Walker.JumpHeight * (jump or 1)
	if math.abs(humanoid.JumpHeight - height) > 1e-3 then
		humanoid.JumpHeight = height
	end
end

-- (titles build, 2026-10-12) a player wearing a title shows it instead of the name tag
local TITLE_ATTRIBUTE: string = (Keys.PlayerAttributes :: any).TitleId or "TitleId"
-- (2026-11-18, NewInkShot Settings; reference/settings_newinkshot/build/systems) the player's settings, nil-safe:
-- SettingsController.Readers (nil off the client tree: every setting then reads as today's game)
local SettingsReaders: any = (function(): any
	local controllers = script:FindFirstAncestor("Controllers")
	local holder = if controllers ~= nil then controllers:FindFirstChild("SettingsController") else nil
	local module = if holder ~= nil then holder:FindFirstChild("Readers") else nil
	if module == nil or not module:IsA("ModuleScript") then
		return nil
	end
	local ok, readers = pcall(require, module)
	return if ok then readers else nil
end)()

local FORWARD_KEYS = { Enum.KeyCode.W, Enum.KeyCode.Up }
local BACK_KEYS = { Enum.KeyCode.S, Enum.KeyCode.Down }
local LEFT_KEYS = { Enum.KeyCode.A, Enum.KeyCode.Left }
local RIGHT_KEYS = { Enum.KeyCode.D, Enum.KeyCode.Right }

-- The plate under `container` (Workspace) once the server marked it ready.
function LobbyWalk.plateIn(container: Instance): Model?
	local plate = container:FindFirstChild(CONFIG.FolderName)
	if plate ~= nil and plate:IsA("Model") and plate:GetAttribute(CONFIG.ReadyAttribute) == true then
		return plate
	end
	return nil
end

-- Where a walker's puppet stands: under its root by `drop`, facing the root's flat look.
function LobbyWalk.feetFrame(rootCFrame: CFrame, drop: number): CFrame
	local yaw = WalkCamera.yawOf(rootCFrame.LookVector, 0)
	return CFrame.new(rootCFrame.Position - Vector3.new(0, drop, 0)) * CFrame.Angles(0, yaw, 0)
end

export type Keys = { Forward: boolean, Back: boolean, Left: boolean, Right: boolean }

-- The move input (x right, y forward, length <= 1) from the keys, the left stick and the touch stick.
function LobbyWalk.moveInput(keys: Keys, stick: Vector2, touch: Vector2): Vector2
	local x = (if keys.Right then 1 else 0) - (if keys.Left then 1 else 0)
	local y = (if keys.Forward then 1 else 0) - (if keys.Back then 1 else 0)
	local move = Vector2.new(x, y) + stick + touch
	local length = move.Magnitude
	return if length > 1 then move / length else move
end

-- The walker's world move direction for a move input and the camera's yaw.
function LobbyWalk.worldMove(move: Vector2, yaw: number): Vector3
	local forward, right = WalkCamera.basis(yaw)
	return right * move.X + forward * move.Y
end

type Entry = {
	Model: Model,
	Local: boolean,
	UserId: number?,
	CombatantId: number?,
	Root: BasePart?,
	Humanoid: Humanoid?,
	Puppet: any?,
	PuppetKey: string?,
	Tag: BillboardGui?,
	Grounded: boolean,
	Prepared: boolean,
	Connections: { RBXScriptConnection },
	PuppetFails: number, -- (audit client_ui_lobby#2) failed builds in a row
	PuppetRetryAt: number, -- os.clock() before which resolve() does not build again
	PuppetWarned: boolean,
}

local function numberAttribute(instance: Instance, name: string): number?
	local value = instance:GetAttribute(name)
	return if type(value) == "number" then value else nil
end

-- (2026-11-12, audit client_ui_lobby#2) a failed display puppet is remembered on its walker: resolve() builds again
-- only after T.PuppetRetry seconds and at most T.PuppetTries times (it used to rebuild and warn every frame for ever).
function LobbyWalk.mayBuildPuppet(entry: any, now: number): boolean
	return entry.Puppet == nil and entry.PuppetFails < T.PuppetTries and now >= entry.PuppetRetryAt
end

-- Notes a failed build on the walker; true the first time (the one warning).
function LobbyWalk.notePuppetFailure(entry: any, now: number): boolean
	entry.PuppetFails += 1
	entry.PuppetRetryAt = now + T.PuppetRetry
	local first = not entry.PuppetWarned
	entry.PuppetWarned = true
	return first
end

-- Whether the player with `userId` wears a title (TitleController draws that over their walker instead).
local function hasTitle(userId: number?): boolean
	local player = if userId ~= nil then Players:GetPlayerByUserId(userId) else nil
	local value = if player ~= nil then player:GetAttribute(TITLE_ATTRIBUTE) else nil
	return value ~= nil and value ~= ""
end

-- (2026-11-18, NewInkShot Settings: SHOW NAMETAGS) Whether the walker of `userId` shows its name tag: no title (above)
-- and the player's ShowNametags on (SettingsController.Readers; on when it can't be read).
function LobbyWalk.tagShown(userId: number?): boolean
	return not hasTitle(userId) and (SettingsReaders == nil or SettingsReaders.flag("ShowNametags", true) == true)
end

local function anyDown(keys: { Enum.KeyCode }): boolean
	for _, key in keys do
		if UserInputService:IsKeyDown(key) then
			return true
		end
	end
	return false
end

-- The gamepad's sticks (x right, y up), deadzoned.
local function padSticks(): (Vector2, Vector2)
	if not UserInputService.GamepadEnabled then
		return Vector2.zero, Vector2.zero
	end
	local left, right = Vector2.zero, Vector2.zero
	for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
		if input.KeyCode == Enum.KeyCode.Thumbstick1 then
			left = Vector2.new(input.Position.X, input.Position.Y)
		elseif input.KeyCode == Enum.KeyCode.Thumbstick2 then
			right = Vector2.new(input.Position.X, input.Position.Y)
		end
	end
	if left.Magnitude < T.StickDeadzone then
		left = Vector2.zero
	end
	if right.Magnitude < T.StickDeadzone then
		right = Vector2.zero
	end
	return left, right
end

function LobbyWalk.new(deps: Deps): View
	local pedestal = LobbyView.new(deps)
	local mode: "Off" | "Pedestal" | "Walk" = "Off"
	local look: Look = {}
	local avatarVisible = true
	local walkEnabled = false
	local suspended = false
	local bound = false
	local plate: Model? = nil
	local entries: { [Model]: Entry } = {}
	local localModel: Model? = nil
	local lingering: Entry? = nil -- the local avatar whose walker went (a deploy): it stands still until Stop
	local camera = WalkCamera.new(CONFIG.Camera :: any, CONFIG.SpawnFacing)
	local cameraAimed = false -- the camera has been put behind this visit's local walker
	-- (2026-10-18, lobby camera) "Match": CameraController follows the walker; "Orbit": WalkCamera (rollback)
	-- (2026-11-03) "Roblox" (the default): Roblox's own camera follows the walker's Humanoid
	local style: CameraStyle = LobbyWalk.styleOf(nil)
	-- (2026-11-03, Roblox) what claimRoblox changed (put back by releaseRoblox), whether this view runs the stock camera
	-- (CameraType Custom), the pose it carries on from after a hold, the Humanoid whose CameraOffset it set
	local robloxClaim: { Subject: Instance?, MinZoom: number, MaxZoom: number }? = nil
	local robloxRunning = false
	local robloxMouse = false
	local robloxResume: CFrame? = nil
	local robloxOffsetOn: Humanoid? = nil
	local followRoot: BasePart? = nil -- the walker root CameraController follows (Match; nil = Scripted, held)
	local menuLook = false -- InputController:SetMenuLook(T.LookReason) is on
	local taggedWalls: Instance? = nil -- the plate's wall folder this client tagged CameraConfig.Collision.PassTag
	local inputApi: any = nil
	local holdGun = false -- (2026-10-18) attribute LobbyGun (read at each walk start): the local avatar holds its primary
	local touch: WalkTouch.Touch? = nil
	local stage: Folder? = nil
	local marker: Part? = nil
	local plateConnections: { RBXScriptConnection } = {}
	local connections: { RBXScriptConnection } = {}
	local dragInput: InputObject? = nil
	local dragLast = Vector2.zero
	local checkAt = 0
	local lastStep = os.clock()
	local moving = false
	local probe = RaycastParams.new()
	probe.FilterType = Enum.RaycastFilterType.Include
	probe.IgnoreWater = true
	local self = {} :: View

	local localUserId = Players.LocalPlayer and Players.LocalPlayer.UserId or 0

	local function canWalk(): boolean
		return mode == "Walk" and walkEnabled and avatarVisible and not suspended and UserInputService:GetFocusedTextBox() == nil
	end

	-- camera input (drags, the wheel, the sticks) only while the lobby screen is up with
	-- the avatar on it, nothing over it, not deploying (SetTurnEnabled) and the room not open
	local function cameraInput(): boolean
		return mode == "Walk" and walkEnabled and avatarVisible and not suspended
	end

	-- (2026-10-18) the live InputController (deps.InputController, else required once on first use)
	local function inputController(): any
		if inputApi == nil then
			local given = (deps :: any).InputController
			if given ~= nil then
				inputApi = given
			else
				local ok, result = pcall(function(): any
					return require(script.Parent.Parent.InputController) :: any
				end)
				inputApi = if ok then result else false
			end
		end
		return if inputApi ~= false then inputApi else nil
	end

	-- (2026-10-18, Match) InputController's look input in Menu (right stick, AddMouseLook, AddVirtualLook; mouse free)
	local function setLook(on: boolean)
		if on == menuLook then
			return
		end
		menuLook = on
		local controller = inputController()
		if controller ~= nil and type(controller.SetMenuLook) == "function" then
			pcall(function()
				controller:SetMenuLook(T.LookReason, on)
			end)
		end
	end

	-- on while walking is allowed (Match style only)
	local function refreshLook()
		setLook(style == "Match" and cameraInput())
	end

	-- (2026-10-18, Match) CameraController follows `root` in Follow mode (a cut: a new walker or the room handing the
	-- camera back); nil = Scripted, the frame holds where it is (the walker went, the room takes the camera)
	local function follow(root: BasePart?)
		if root == followRoot then
			return
		end
		followRoot = root
		local api = deps.CameraController
		pcall(function()
			if root ~= nil then
				api:SetSubject(root)
				api:SetFormProfile("Kid")
				api:SetBoomModifier(T.CameraKey, 0) -- third person (CameraConfig.FirstPerson.ThirdPersonBoomKeys)
				if api:GetMode() ~= "Follow" then
					api:SetMode("Follow", true)
				end
			else
				api:SetMode("Scripted")
			end
		end)
	end

	-- (2026-11-03, Roblox) InputController leaves the free mouse to the stock camera while it runs (RMB orbit)
	local function setRobloxMouse(on: boolean)
		if on == robloxMouse then
			return
		end
		robloxMouse = on
		local controller = inputController()
		if controller ~= nil and type(controller.SetRobloxMouse) == "function" then
			pcall(function()
				controller:SetRobloxMouse(T.LookReason, on)
			end)
		end
		if on and UserInputService.MouseBehavior == Enum.MouseBehavior.LockCenter then
			UserInputService.MouseBehavior = Enum.MouseBehavior.Default -- a match's lock never carries into the lobby
		end
	end

	-- (2026-11-03, Roblox) the lobby's zoom range (attributes on this module, else RobloxMinZoom / the player's own max)
	local function robloxZoom(playerMax: number): (number, number)
		return LobbyWalk.zoomRange(script:GetAttribute(T.MinZoomAttribute), script:GetAttribute(T.MaxZoomAttribute), playerMax)
	end

	-- (2026-11-03, Roblox) takes the camera for the stock Roblox camera once per walk: CameraController leaves the
	-- CameraType alone (it stays Scripted), the wheel's zoom range is the lobby's; releaseRoblox puts all of it back
	local function claimRoblox()
		if robloxClaim ~= nil then
			return
		end
		local player = Players.LocalPlayer
		local current = Workspace.CurrentCamera
		local claim = {
			Subject = if current ~= nil then current.CameraSubject else nil,
			MinZoom = if player ~= nil then player.CameraMinZoomDistance else 0.5,
			MaxZoom = if player ~= nil then player.CameraMaxZoomDistance else 128,
		}
		robloxClaim = claim
		pcall(function()
			deps.CameraController:SetRobloxCamera(T.LookReason, true)
		end)
		if player ~= nil then
			local low, high = robloxZoom(claim.MaxZoom)
			pcall(function()
				player.CameraMaxZoomDistance = high
				player.CameraMinZoomDistance = low
			end)
		end
	end

	-- (2026-11-03, Roblox) the frame holds where it is: CameraType Scriptable (the stock camera stops and takes no input)
	local function holdRoblox()
		local current = Workspace.CurrentCamera
		if robloxRunning and current ~= nil then
			robloxResume = current.CFrame -- carry on looking this way when it runs again
		end
		robloxRunning = false
		setRobloxMouse(false)
		if current ~= nil and current.CameraType ~= Enum.CameraType.Scriptable then
			current.CameraType = Enum.CameraType.Scriptable
		end
	end

	-- (2026-11-03, Roblox) Roblox's camera follows `humanoid` (CameraType Custom, its CameraSubject; focus on the kid's head)
	local function runRoblox(humanoid: Humanoid)
		local current = Workspace.CurrentCamera
		if current == nil then
			return
		end
		claimRoblox()
		if robloxOffsetOn ~= humanoid then
			robloxOffsetOn = humanoid
			local root = humanoid.RootPart
			local lift = LobbyWalk.stockFocusLift(humanoid.RigType, humanoid.AutomaticScalingEnabled, if root ~= nil then root.Size.Y else CONFIG.Walker.RootSize.Y)
			pcall(function()
				humanoid.CameraOffset = LobbyWalk.robloxOffset(lift, DROP, T.RobloxFocusHeight)
			end)
		end
		if current.CameraSubject ~= humanoid then
			current.CameraSubject = humanoid
		end
		if current.CameraType ~= Enum.CameraType.Custom then
			-- back from this view's own hold: carry on from the held pose (consumed once); if something else switched
			-- the CameraType while Roblox's camera ran, the current frame is its latest: just switch back
			local resume = if robloxRunning then nil else robloxResume
			robloxResume = nil
			if resume ~= nil then
				current.CFrame = resume
			end
			current.CameraType = Enum.CameraType.Custom
		end
		if math.abs(current.FieldOfView - T.RobloxFov) > 0.01 then
			current.FieldOfView = T.RobloxFov
		end
		robloxRunning = true
		setRobloxMouse(true)
	end

	-- (2026-11-03, Roblox) gives everything back (the walk ends): the frame holds (Scriptable), the old CameraSubject, the
	-- player's zoom range, the walker's CameraOffset, CameraController forcing Scriptable again
	local function releaseRoblox()
		holdRoblox()
		robloxResume = nil
		local humanoid = robloxOffsetOn
		robloxOffsetOn = nil
		if humanoid ~= nil and humanoid.Parent ~= nil then
			pcall(function()
				humanoid.CameraOffset = Vector3.zero
			end)
		end
		local claim = robloxClaim
		if claim == nil then
			return
		end
		robloxClaim = nil
		local player = Players.LocalPlayer
		local current = Workspace.CurrentCamera
		if current ~= nil then
			local subject = claim.Subject
			if subject == nil or subject.Parent == nil then
				local character = if player ~= nil then player.Character else nil
				subject = if character ~= nil then character:FindFirstChildOfClass("Humanoid") else nil
			end
			pcall(function()
				current.CameraSubject = subject
			end)
		end
		if player ~= nil then
			pcall(function()
				player.CameraMinZoomDistance = claim.MinZoom
				player.CameraMaxZoomDistance = claim.MaxZoom
			end)
		end
		pcall(function()
			deps.CameraController:SetRobloxCamera(T.LookReason, false)
		end)
	end

	-- the yaw the walk is relative to: the match camera's aim (Match) or WalkCamera's (Orbit)
	-- (2026-11-03) Roblox: the rendered camera's flat look
	local function cameraYaw(): number
		if style == "Roblox" then
			local current = Workspace.CurrentCamera
			if current ~= nil then
				return WalkCamera.yawOf(current.CFrame.LookVector, camera.Yaw)
			end
		end
		if style == "Match" then
			local ok, yaw = pcall(function(): any
				return deps.CameraController:GetYawPitch()
			end)
			if ok and type(yaw) == "number" then
				return yaw
			end
		end
		return camera.Yaw
	end

	local function lookKey(entry: Entry): string
		if not entry.Local then
			return tostring(entry.CombatantId)
		end
		if not holdGun then
			return tostring(look.CombatantId or entry.CombatantId) -- (2026-10-18) unarmed: a loadout change rebuilds nothing
		end
		return table.concat({ tostring(look.CombatantId or entry.CombatantId), tostring(look.WeaponId), tostring(look.SkinId) }, "|")
	end

	local function destroyPuppet(entry: Entry)
		local puppet = entry.Puppet
		if puppet ~= nil then
			entry.Puppet = nil
			pcall(function()
				puppet:Destroy()
			end)
		end
	end

	local function setState(entry: Entry)
		local puppet = entry.Puppet
		if puppet ~= nil and type(puppet.SetState) == "function" then
			local state = if entry.Grounded then ID.KidGround else ID.KidAir
			pcall(function()
				puppet:SetState(state)
			end)
		end
	end

	local function standFrame(entry: Entry): CFrame?
		local root = entry.Root
		if root == nil then
			return nil
		end
		local frame = LobbyWalk.feetFrame(root.CFrame, DROP)
		if entry.Local and not avatarVisible then
			frame -= Vector3.new(0, T.HiddenDrop, 0)
		end
		return frame
	end

	local function buildPuppet(entry: Entry)
		destroyPuppet(entry)
		local frame = standFrame(entry)
		if frame == nil then
			return
		end
		local options: { [string]: any } = {
			CFrame = frame,
			UserId = entry.UserId,
			CombatantId = if entry.Local then (look.CombatantId or entry.CombatantId) else entry.CombatantId,
			WeaponId = if entry.Local and holdGun then look.WeaponId else nil,
			Skin = if entry.Local and holdGun then look.SkinId else nil,
			Color = look.Color,
			Emote = "None",
			-- (2026-10-18) nobody holds a gun on the plate (the local avatar and every other walker; without this a
			-- display puppet falls back to its combatant's equipped weapon). LobbyGun = true: the 2026-10-12 look.
			Unarmed = not holdGun,
		}
		local ok, result = pcall(function(): any
			return deps.CharacterVisualController:CreateDisplayPuppet(options :: any)
		end)
		if ok and result ~= nil then
			entry.Puppet = result
			entry.PuppetKey = lookKey(entry)
			entry.PuppetFails = 0
			setState(entry)
		elseif LobbyWalk.notePuppetFailure(entry, os.clock()) then
			warn("[LobbyWalk] display puppet failed: " .. tostring(result))
		end
	end

	local function buildTag(entry: Entry)
		local root = entry.Root
		local folder = stage
		if entry.Local or root == nil or folder == nil or entry.Tag ~= nil then
			return
		end
		local name = entry.Model:GetAttribute(CONFIG.Attributes.DisplayName)
		local tag = Instance.new("BillboardGui")
		tag.Name = "Tag_" .. entry.Model.Name
		tag.Adornee = root
		tag.Size = UDim2.fromOffset(240, 34)
		tag.StudsOffsetWorldSpace = Vector3.new(0, CONFIG.NameTag.Height, 0)
		tag.MaxDistance = CONFIG.NameTag.MaxDistance
		tag.LightInfluence = 0
		tag.AlwaysOnTop = false
		local label = Instance.new("TextLabel")
		label.Name = "Name"
		label.BackgroundTransparency = 1
		label.Size = UDim2.fromScale(1, 1)
		label.Font = T.TagFont
		label.TextSize = T.TagTextSize
		label.TextColor3 = Color3.new(1, 1, 1)
		label.Text = if type(name) == "string" then name else entry.Model.Name
		local stroke = Instance.new("UIStroke")
		stroke.Color = Color3.fromRGB(20, 18, 30)
		stroke.Thickness = 2
		stroke.Parent = label
		label.Parent = tag
		tag.Enabled = LobbyWalk.tagShown(entry.UserId)
		tag.Parent = folder
		entry.Tag = tag
	end

	-- the humanoid states a lobby walker never needs (its owner's client runs them)
	local function prepare(entry: Entry)
		local humanoid = entry.Humanoid
		if not entry.Local or entry.Prepared or humanoid == nil then
			return
		end
		entry.Prepared = true
		for _, state in {
			Enum.HumanoidStateType.Climbing,
			Enum.HumanoidStateType.Swimming,
			Enum.HumanoidStateType.Seated,
			Enum.HumanoidStateType.FallingDown,
			Enum.HumanoidStateType.Ragdoll,
			Enum.HumanoidStateType.Dead,
		} do
			pcall(function()
				humanoid:SetStateEnabled(state, false)
			end)
		end
	end

	-- the walker's parts may arrive after the model: look again until they are there
	local function resolve(entry: Entry)
		local model = entry.Model
		if entry.Root == nil or (entry.Root :: BasePart).Parent ~= model then
			local root = model:FindFirstChild("HumanoidRootPart")
			entry.Root = if root ~= nil and root:IsA("BasePart") then root else nil
		end
		if entry.Humanoid == nil then
			entry.Humanoid = model:FindFirstChildOfClass("Humanoid")
		end
		if entry.Root ~= nil then
			if LobbyWalk.mayBuildPuppet(entry, os.clock()) then
				buildPuppet(entry)
			end
			buildTag(entry)
			prepare(entry)
		end
	end

	local function dropLingering()
		local entry = lingering
		if entry ~= nil then
			lingering = nil
			destroyPuppet(entry)
		end
	end

	-- `keepLocal`: the server removed the walker (a deploy: its ink is closing in): the local avatar stays where it
	-- stood, unchanged, until Stop or a new walker
	local function removeEntry(model: Instance, keepLocal: boolean?)
		local entry = entries[model :: Model]
		if entry == nil then
			return
		end
		entries[model :: Model] = nil
		if entry.Local and keepLocal == true and entry.Puppet ~= nil then
			dropLingering()
			lingering = entry
		else
			destroyPuppet(entry)
		end
		if entry.Tag ~= nil then
			entry.Tag:Destroy()
		end
		for _, connection in entry.Connections do
			connection:Disconnect()
		end
		if localModel == model then
			localModel = nil
		end
	end

	local function addEntry(child: Instance)
		if not child:IsA("Model") or entries[child] ~= nil then
			return
		end
		local userId = numberAttribute(child, CONFIG.Attributes.UserId)
		local entry: Entry = {
			Model = child,
			Local = userId ~= nil and userId == localUserId,
			UserId = userId,
			CombatantId = numberAttribute(child, CONFIG.Attributes.CombatantId),
			Root = nil,
			Humanoid = nil,
			Puppet = nil,
			PuppetKey = nil,
			Tag = nil,
			Grounded = true,
			Prepared = false,
			Connections = {},
			PuppetFails = 0,
			PuppetRetryAt = 0,
			PuppetWarned = false,
		}
		entries[child] = entry
		if entry.Local then
			localModel = child
			cameraAimed = false
			dropLingering()
		end
		table.insert(entry.Connections, child:GetAttributeChangedSignal(CONFIG.Attributes.CombatantId):Connect(function()
			entry.CombatantId = numberAttribute(child, CONFIG.Attributes.CombatantId)
			if entry.Root ~= nil and entry.PuppetKey ~= lookKey(entry) then
				buildPuppet(entry) -- the avatar of the combatant that now exists
			end
		end))
		local player = if entry.UserId ~= nil and not entry.Local then Players:GetPlayerByUserId(entry.UserId) else nil
		if player ~= nil then
			table.insert(entry.Connections, player:GetAttributeChangedSignal(TITLE_ATTRIBUTE):Connect(function()
				local tag = entry.Tag
				if tag ~= nil then
					tag.Enabled = LobbyWalk.tagShown(entry.UserId)
				end
			end))
		end
		resolve(entry)
	end

	local function detach()
		for _, connection in plateConnections do
			connection:Disconnect()
		end
		table.clear(plateConnections)
		local models: { Model } = {}
		for model in entries do
			table.insert(models, model)
		end
		for _, model in models do
			removeEntry(model)
		end
		dropLingering()
		plate = nil
		localModel = nil
		local walls = taggedWalls
		if walls ~= nil then
			taggedWalls = nil
			pcall(function()
				CollectionService:RemoveTag(walls, CameraConfig.Collision.PassTag)
			end)
		end
	end

	local function attach(model: Model)
		detach()
		plate = model
		local blockers: { Instance } = {}
		for _, name in { "Base", "Props" } do
			local folder = model:FindFirstChild(name)
			if folder ~= nil then
				table.insert(blockers, folder)
			end
		end
		probe.FilterDescendantsInstances = blockers
		-- (2026-10-18, Match) the invisible edge wall never pushes the match camera in (it only keeps walkers on)
		local walls = model:FindFirstChild(T.WallsName)
		if style == "Match" and walls ~= nil then
			local tagged = pcall(function()
				CollectionService:AddTag(walls, CameraConfig.Collision.PassTag)
			end)
			taggedWalls = if tagged then walls else nil
		end
		local walkers = model:FindFirstChild(CONFIG.WalkersName)
		if walkers ~= nil then
			table.insert(plateConnections, walkers.ChildAdded:Connect(addEntry))
			table.insert(plateConnections, walkers.ChildRemoved:Connect(function(child: Instance)
				removeEntry(child, true)
			end))
			for _, child in walkers:GetChildren() do
				addEntry(child)
			end
		end
		-- (2026-11-18, NewInkShot Settings: SHOW NAMETAGS) the setting shows / hides every tag at once
		if SettingsReaders ~= nil then
			table.insert(plateConnections, SettingsReaders.changed("ShowNametags", function()
				for _, entry in entries do
					local tag = entry.Tag
					if tag ~= nil then
						tag.Enabled = LobbyWalk.tagShown(entry.UserId)
					end
				end
			end) :: any)
		end
	end

	local function stopMoving()
		local entry = if localModel ~= nil then entries[localModel] else nil
		local humanoid = if entry ~= nil then entry.Humanoid else nil
		if moving and humanoid ~= nil then
			humanoid:Move(Vector3.zero, false)
			humanoid.Jump = false
		end
		moving = false
	end

	-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) steer()'s keys, one table refilled every frame (moveInput only reads it)
	local steerKeys: Keys = { Forward = false, Back = false, Left = false, Right = false }

	-- the local walker follows the controls (camera-relative)
	local function steer()
		if not canWalk() then
			stopMoving()
			return
		end
		local entry = if localModel ~= nil then entries[localModel] else nil
		local humanoid = if entry ~= nil then entry.Humanoid else nil
		if humanoid == nil then
			return
		end
		local selected = GuiService.SelectedObject ~= nil
		local left = padSticks()
		-- (2026-11-03) Roblox style: the Left / Right arrows turn Roblox's camera (its own keys) instead of strafing
		local arrows = style ~= "Roblox"
		local keys = steerKeys
		keys.Forward = anyDown(FORWARD_KEYS)
		keys.Back = anyDown(BACK_KEYS)
		keys.Left = if arrows then anyDown(LEFT_KEYS) else UserInputService:IsKeyDown(Enum.KeyCode.A)
		keys.Right = if arrows then anyDown(RIGHT_KEYS) else UserInputService:IsKeyDown(Enum.KeyCode.D)
		local touchMove = if touch ~= nil then touch.Move else Vector2.zero
		local move = LobbyWalk.moveInput(keys, if selected then Vector2.zero else left, touchMove)
		LobbyWalk.applyAdminScale(humanoid, Players.LocalPlayer) -- (admin dashboard 2026-10-14)
		humanoid:Move(LobbyWalk.worldMove(move, cameraYaw()), false)
		moving = true
		local jump = UserInputService:IsKeyDown(Enum.KeyCode.Space)
			or (not selected and UserInputService.GamepadEnabled and UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonA))
			or (touch ~= nil and touch.Jump)
		if jump then
			humanoid.Jump = true
		end
	end

	-- (2026-10-18, Match) the match camera follows this visit's walker; before it is there, the match camera's first
	-- frame behind the spawn pad; once it went (a deploy), the frame holds
	local function matchCamera()
		local entry = if localModel ~= nil then entries[localModel] else nil
		local root = if entry ~= nil then entry.Root else nil
		if root ~= nil and root.Parent ~= nil then
			cameraAimed = true
			follow(root)
			return
		end
		follow(nil)
		local current = Workspace.CurrentCamera
		if not cameraAimed and current ~= nil then
			current.CameraType = Enum.CameraType.Scriptable
			current.CFrame = LobbyWalk.padPose(CONFIG.Origin, CONFIG.SpawnFacing)
			current.Focus = CFrame.new(CONFIG.Origin)
		end
	end

	-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) a first frame's distance (two attribute reads), worked out only when a
	-- first frame is placed (robloxCamera did it every frame for nothing)
	local function robloxStartDistance(): number
		local low, high = robloxZoom(if robloxClaim ~= nil then robloxClaim.MaxZoom else 128)
		return math.clamp(T.RobloxStartDistance, low, high)
	end

	-- (2026-11-03, Roblox) Roblox's own camera follows this visit's walker while camera input is allowed; under a menu,
	-- the editor / shop preview, an admin spectate or once the walker went (a deploy) the frame holds; before the walker
	-- is there, Roblox's first frame behind the spawn pad
	local function robloxCamera()
		local current = Workspace.CurrentCamera
		if current == nil then
			return
		end
		claimRoblox()
		local player = Players.LocalPlayer
		local entry = if localModel ~= nil then entries[localModel] else nil
		local root = if entry ~= nil then entry.Root else nil
		local humanoid = if entry ~= nil then entry.Humanoid else nil
		if root ~= nil and root.Parent ~= nil and humanoid ~= nil and humanoid.Parent ~= nil then
			if not cameraAimed then
				-- a new walker: Roblox's camera starts behind it at Roblox's default zoom and keeps that direction
				cameraAimed = true
				local feet = root.Position - Vector3.yAxis * DROP
				local pose = LobbyWalk.robloxPose(feet, WalkCamera.yawOf(root.CFrame.LookVector, CONFIG.SpawnFacing), robloxStartDistance(), T.RobloxStartPitch)
				holdRoblox()
				robloxResume = pose
				current.CFrame = pose
				current.Focus = CFrame.new(feet + Vector3.yAxis * T.RobloxFocusHeight)
			end
			local watched = if player ~= nil then player:GetAttribute(T.SpectateAttribute) else nil
			if cameraInput() and (watched == nil or watched == "") then
				runRoblox(humanoid)
			else
				holdRoblox()
			end
			return
		end
		holdRoblox()
		if not cameraAimed then
			current.CFrame = LobbyWalk.robloxPose(CONFIG.Origin, CONFIG.SpawnFacing, robloxStartDistance(), T.RobloxStartPitch)
			current.Focus = CFrame.new(CONFIG.Origin + Vector3.yAxis * T.RobloxFocusHeight)
			if math.abs(current.FieldOfView - T.RobloxFov) > 0.01 then
				current.FieldOfView = T.RobloxFov
			end
		end
	end

	local function writeCamera(dt: number)
		if style == "Roblox" then
			robloxCamera()
			return
		end
		if style == "Match" then
			matchCamera()
			return
		end
		local current = Workspace.CurrentCamera
		if current == nil then
			return
		end
		if walkEnabled and avatarVisible then
			local _, right = padSticks()
			if right ~= Vector2.zero then
				WalkCamera.stick(camera, right.X, right.Y, dt)
			end
		end
		local entry = if localModel ~= nil then entries[localModel] else nil
		local root = if entry ~= nil then entry.Root else nil
		local target: Vector3? = nil
		if root ~= nil and root.Parent ~= nil then
			if not cameraAimed then
				cameraAimed = true
				camera.Yaw = WalkCamera.yawOf(root.CFrame.LookVector, camera.Yaw)
				camera.Pitch = CONFIG.Camera.Pitch
				camera.Focus = nil
			end
			target = root.Position - Vector3.new(0, DROP - CONFIG.Camera.FocusHeight, 0)
		elseif camera.Focus == nil then
			target = CONFIG.Origin + Vector3.new(0, CONFIG.Camera.FocusHeight, 0) -- no walker yet: the spawn pad
		end
		if target ~= nil then
			WalkCamera.follow(camera, target, dt) -- (no walker any more: the camera holds where it is)
		end
		local full, focus = WalkCamera.pose(camera)
		local hit = Workspace:Raycast(focus, full.Position - focus, probe)
		local distance = WalkCamera.pull(camera, if hit ~= nil then hit.Distance else nil)
		current.CameraType = Enum.CameraType.Scriptable
		current.FieldOfView = CONFIG.Camera.Fov
		current.CFrame = WalkCamera.at(camera, distance)
		current.Focus = CFrame.new(focus)
	end

	local function step()
		if mode ~= "Walk" then
			return
		end
		local now = os.clock()
		local dt = math.clamp(now - lastStep, 0, 0.1)
		lastStep = now
		local current = plate
		if current == nil or current.Parent == nil then
			-- the plate went away (rollback at runtime): the pedestal again
			local wasLook = look
			self:Stop()
			self:Start(wasLook)
			return
		end
		for _, entry in entries do
			resolve(entry)
			local root = entry.Root
			local puppet = entry.Puppet
			if root == nil or root.Parent == nil or puppet == nil then
				continue -- a walker on its way out keeps its last pose until it is removed
			end
			local frame = standFrame(entry) :: CFrame
			local grounded: boolean
			if entry.Local then
				local humanoid = entry.Humanoid
				grounded = humanoid == nil or humanoid.FloorMaterial ~= Enum.Material.Air
			else
				-- (2026-11-13, round 4 perf, audit client_ui_lobby#33) the probe stays every frame (plate parts stream in and out, so a
				-- still walker's answer can change); only its vectors are made once now
				local feet = root.Position - FEET_DROP
				grounded = Workspace:Raycast(feet + PROBE_LIFT, PROBE_DOWN, probe) ~= nil
			end
			pcall(setPuppetFrame, puppet, frame) -- (2026-11-13, round 4 perf, audit client_ui_lobby#33) no closure per walker
			if grounded ~= entry.Grounded then
				entry.Grounded = grounded
				setState(entry)
			end
			if entry.Local and marker ~= nil then
				(marker :: Part).CFrame = frame * CFrame.new(0, -T.MarkerDrop, 0)
			end
		end
		steer()
		refreshLook() -- (2026-10-18)
		if touch ~= nil then
			touch:SetVisible(canWalk())
		end
		if not suspended then
			writeCamera(dt)
		end
	end

	local function bind()
		if not bound then
			RunService:BindToRenderStep(T.RenderName, T.Priority, step)
			bound = true
		end
	end

	local function unbind()
		if bound then
			RunService:UnbindFromRenderStep(T.RenderName)
			bound = false
		end
	end

	local function startWalk(model: Model)
		mode = "Walk"
		lastStep = os.clock()
		cameraAimed = false
		camera.Focus = nil
		style = LobbyWalk.styleOf(script:GetAttribute(T.StyleAttribute)) -- (2026-10-18) per visit
		holdGun = script:GetAttribute(T.GunAttribute) == true
		followRoot = nil
		local folder = Instance.new("Folder")
		folder.Name = T.FolderName
		local part = Instance.new("Part")
		part.Name = T.MarkerName
		part.Size = Vector3.new(1, 0.1, 1)
		part.Transparency = 1
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.CFrame = CFrame.new(CONFIG.Origin)
		part.Parent = folder
		folder.Parent = Workspace
		stage = folder
		marker = part
		attach(model)
		local player = Players.LocalPlayer
		local gui = if player ~= nil then player:FindFirstChildOfClass("PlayerGui") else nil
		if touch == nil and UserInputService.TouchEnabled and gui ~= nil then
			touch = WalkTouch.new(gui)
		end
		local stick = touch
		if stick ~= nil and type((stick :: any).SetCameraSink) == "function" then
			-- (2026-11-03) Roblox style: the stick's zone sinks its finger, so Roblox's touch camera only sees the others
			(stick :: any):SetCameraSink(style == "Roblox")
		end
		pcall(function()
			deps.CameraController:SetMode("Scripted")
		end)
		currentView = self
		bind()
		step()
	end

	local function stopWalk()
		if currentView == self then
			currentView = nil
		end
		stopMoving()
		unbind()
		dragInput = nil
		detach()
		setLook(false) -- (2026-10-18) no camera look off the plate
		if style == "Roblox" or robloxClaim ~= nil then
			releaseRoblox() -- (2026-11-03) Roblox's camera gives the camera back (held, Scriptable)
		end
		if touch ~= nil then
			touch:SetVisible(false)
		end
		if stage ~= nil then
			stage:Destroy()
			stage = nil
			marker = nil
		end
	end

	function self.Start(_self: View, newLook: Look)
		if mode ~= "Off" then
			self:SetLook(newLook)
			return
		end
		look = table.clone(newLook)
		pedestal:SetLook(newLook)
		local model = LobbyWalk.plateIn(Workspace)
		if model ~= nil then
			startWalk(model)
		else
			mode = "Pedestal"
			checkAt = os.clock() + T.PlateCheck
			pedestal:Start(newLook)
		end
	end

	function self.SetLook(_self: View, newLook: Look)
		local before = look
		look = table.clone(newLook)
		pedestal:SetLook(newLook)
		if mode ~= "Walk" then
			return
		end
		local entry = if localModel ~= nil then entries[localModel] else nil
		if entry ~= nil and entry.Root ~= nil and entry.PuppetKey ~= lookKey(entry) then
			buildPuppet(entry)
		end
		local color = newLook.Color
		if color ~= nil and color ~= before.Color then
			for _, other in entries do
				local puppet = other.Puppet
				if puppet ~= nil then
					pcall(function()
						puppet:SetColor(color)
					end)
				end
			end
		end
	end

	function self.SetAvatarVisible(_self: View, visible: boolean)
		avatarVisible = visible
		pedestal:SetAvatarVisible(visible)
		if not visible then
			stopMoving()
			dragInput = nil
		end
		refreshLook() -- (2026-10-18) no camera look under the editor / shop
	end

	function self.SetTurnEnabled(_self: View, enabled: boolean, buttons: boolean?)
		walkEnabled = enabled
		pedestal:SetTurnEnabled(enabled, buttons)
		if not enabled then
			stopMoving()
			dragInput = nil
		end
		refreshLook() -- (2026-10-18) no camera look under a menu, back on the lobby screen
	end

	function self.Turn(_self: View, dx: number)
		if mode == "Walk" and style == "Roblox" then
			-- (2026-11-03) a scripted drag of dx pixels at the orbit camera's drag rate: the view turns about its focus and
			-- Roblox's camera carries on from it
			local current = Workspace.CurrentCamera
			if current ~= nil then
				local pivot = CFrame.new(current.Focus.Position)
				current.CFrame = pivot * CFrame.Angles(0, -dx * CONFIG.Camera.DragSensitivity, 0) * pivot:Inverse() * current.CFrame
				if not robloxRunning then
					robloxResume = current.CFrame
				end
			end
		elseif mode == "Walk" and style == "Match" then
			-- (2026-10-18) a scripted drag of dx pixels at the orbit camera's drag rate, through the match camera's look
			pcall(function()
				deps.CameraController:AddLook(-dx * CONFIG.Camera.DragSensitivity, 0)
			end)
		elseif mode == "Walk" then
			WalkCamera.drag(camera, dx, 0)
		else
			pedestal:Turn(dx)
		end
	end

	-- (weapon showroom) the room has the camera: no camera writes and no input until Resume
	function self.Suspend(_self: View)
		if suspended then
			return
		end
		suspended = true
		pedestal:Suspend()
		stopMoving()
		dragInput = nil
		setLook(false)
		-- (2026-10-18, Match) the room writes the camera: CameraController goes Scripted now (the room reads the mode
		-- right after this call and leaves it); the next step after Resume cuts back to following the walker
		if mode == "Walk" and style == "Match" then
			follow(nil)
			pcall(function()
				deps.CameraController:SetMode("Scripted")
			end)
		elseif mode == "Walk" and style == "Roblox" then
			holdRoblox() -- (2026-11-03) the room writes the camera; Roblox's carries on looking the same way after Resume
		end
	end

	function self.Resume(_self: View)
		if not suspended then
			return
		end
		suspended = false
		pedestal:Resume()
		lastStep = os.clock()
	end

	function self.Stop(_self: View)
		suspended = false
		if mode == "Walk" then
			local matchStyle = style == "Match"
			local robloxStyle = style == "Roblox"
			stopWalk() -- (2026-11-03) Roblox style: releaseRoblox, the frame holds (Scriptable)
			followRoot = nil
			pcall(function()
				local api = deps.CameraController
				if matchStyle then
					-- (2026-10-18) give the match camera back its own subject (the character) with the same eased hand-over
					-- as before (Scripted -> Follow), whether it was holding or following the walker
					api:SetSubject(nil)
					api:SetBoomModifier(T.CameraKey, nil)
					api:SetMode("Scripted")
				elseif robloxStyle then
					-- (2026-11-03) the match camera takes over from Roblox's last frame with the same eased hand-over
					api:SetSubject(nil)
					api:SetMode("Scripted")
				end
				api:SetMode("Follow")
			end)
		elseif mode == "Pedestal" then
			pedestal:Stop()
		end
		mode = "Off"
	end

	function self.IsActive(_self: View): boolean
		return mode ~= "Off"
	end

	function self.GetState(_self: View): { [string]: any }
		local entry = if localModel ~= nil then entries[localModel] else nil
		local root = if entry ~= nil then entry.Root else nil
		local walkers, puppets = 0, 0
		for _, other in entries do
			walkers += 1
			if other.Puppet ~= nil then
				puppets += 1
			end
		end
		local state: { [string]: any } = {
			Mode = mode,
			Active = mode ~= "Off",
			Walkers = walkers,
			Puppets = puppets,
			LocalWalker = entry ~= nil,
			Position = if root ~= nil then tostring(root.Position - CONFIG.Origin) else nil,
			Grounded = if entry ~= nil then entry.Grounded else nil,
			Moving = moving,
			WalkEnabled = walkEnabled,
			TurnEnabled = walkEnabled,
			AvatarVisible = avatarVisible,
			Suspended = suspended,
			CameraBound = bound and not suspended,
			CameraYaw = math.deg(cameraYaw()),
			CameraPitch = if style == "Orbit" then math.deg(camera.Pitch) else nil, -- Match: CameraController's debug state
			CameraDistance = if style == "Orbit" then camera.Distance else nil,
			-- (2026-10-18, lobby camera) the style, whether CameraController follows the walker, the match mouse look
			CameraStyle = style,
			Following = followRoot ~= nil,
			MenuLook = menuLook,
			-- (2026-11-03, Roblox) Roblox's camera runs (Custom), the CameraType, its zoom (studs to the focus), FOV
			RobloxRunning = if style == "Roblox" then robloxRunning else nil,
			CameraType = if Workspace.CurrentCamera ~= nil then Workspace.CurrentCamera.CameraType.Name else nil,
			RobloxZoom = if style == "Roblox" and Workspace.CurrentCamera ~= nil
				then (Workspace.CurrentCamera.CFrame.Position - Workspace.CurrentCamera.Focus.Position).Magnitude
				else nil,
			Fov = if Workspace.CurrentCamera ~= nil then Workspace.CurrentCamera.FieldOfView else nil,
			Touch = touch ~= nil,
			WeaponId = look.WeaponId,
			SkinId = look.SkinId,
		}
		if mode ~= "Walk" then
			state.Pedestal = pedestal:GetState()
		end
		return state
	end

	-- (titles) the local avatar while it shows: the walking puppet, or the pedestal's in pedestal mode
	function self.GetAvatar(_self: View): { Puppet: any, Form: string, Ink: Color3? }?
		if mode == "Pedestal" then
			local ok, avatar = pcall(function(): any
				return (pedestal :: any):GetAvatar()
			end)
			return if ok then avatar else nil
		end
		if mode ~= "Walk" or suspended or not avatarVisible then
			return nil
		end
		local entry = if localModel ~= nil then entries[localModel] else lingering
		if entry == nil or entry.Puppet == nil then
			return nil
		end
		return { Puppet = entry.Puppet, Form = "Kid", Ink = look.Color }
	end

	-- (titles) every walker on the plate with its puppet (UserId nil = a walker without the attribute)
	;(self :: any).GetWalkers = function(_self: View): { { UserId: number?, Local: boolean, Puppet: any, Root: BasePart? } }
		local list = {}
		if mode ~= "Walk" then
			return list
		end
		for _, entry in entries do
			table.insert(list, { UserId = entry.UserId, Local = entry.Local, Puppet = entry.Puppet, Root = entry.Root })
		end
		return list
	end

	function self.Destroy(_self: View)
		self:Stop()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
		if touch ~= nil then
			touch:Destroy()
			touch = nil
		end
		pedestal:Destroy()
	end

	-- the pedestal stands in until the plate is there
	table.insert(connections, RunService.Heartbeat:Connect(function()
		if mode ~= "Pedestal" or suspended or os.clock() < checkAt then
			return
		end
		checkAt = os.clock() + T.PlateCheck
		local model = LobbyWalk.plateIn(Workspace)
		if model ~= nil then
			pedestal:Stop()
			startWalk(model)
		end
	end))

	-- camera drags (either mouse button, or a finger the thumbstick did not take) and the wheel, on the open 3D area
	-- only: anything a GUI took (the lobby's buttons) never moves the camera. (2026-10-18) Match style: the drags turn the
	-- match camera through InputController (AddMouseLook / AddVirtualLook: the match's sensitivities; the right stick
	-- through its menu look), the cursor stays free; no wheel zoom
	table.insert(connections, UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or not cameraInput() then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.Touch then
			local viewport = if Workspace.CurrentCamera ~= nil then Workspace.CurrentCamera.ViewportSize else Vector2.new(1920, 1080)
			if touch ~= nil and touch:Claim(input, viewport) then
				return
			end
			if style == "Roblox" then
				return -- (2026-11-03) Roblox's touch camera takes the other fingers (drag = orbit, pinch = zoom)
			end
			if dragInput == nil then
				dragInput = input
				dragLast = Vector2.new(input.Position.X, input.Position.Y)
			end
		elseif (kind == Enum.UserInputType.MouseButton1 or kind == Enum.UserInputType.MouseButton2) and dragInput == nil and style ~= "Roblox" then
			-- (2026-11-03) Roblox style: Roblox's camera takes the right button (orbit) and the wheel itself
			dragInput = input
			dragLast = UserInputService:GetMouseLocation()
		end
	end))
	table.insert(connections, UserInputService.InputChanged:Connect(function(input: InputObject, processed: boolean)
		if touch ~= nil and touch:Changed(input) then
			return
		end
		local kind = input.UserInputType
		if kind == Enum.UserInputType.MouseWheel then
			if not processed and cameraInput() and style == "Orbit" then
				WalkCamera.zoom(camera, -input.Position.Z * CONFIG.Camera.WheelStep)
			end
			return
		end
		local held = dragInput
		if held == nil then
			return
		end
		local position: Vector2? = nil
		if kind == Enum.UserInputType.MouseMovement and held.UserInputType ~= Enum.UserInputType.Touch then
			position = UserInputService:GetMouseLocation()
		elseif kind == Enum.UserInputType.Touch and input == held then
			position = Vector2.new(input.Position.X, input.Position.Y)
		end
		if position ~= nil then
			local delta = position - dragLast
			dragLast = position
			local controller = if style == "Match" then inputController() else nil
			if controller ~= nil then
				-- (2026-10-18) the match's look: a mouse drag at MouseSensitivity (the cursor stays free), a finger at
				-- TouchSensitivity, InvertY for both (menu look is on while camera input is)
				pcall(function()
					if held.UserInputType == Enum.UserInputType.Touch then
						controller:AddVirtualLook(delta)
					else
						controller:AddMouseLook(delta)
					end
				end)
			elseif style == "Orbit" then
				WalkCamera.drag(camera, delta.X, delta.Y)
			end
		end
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(input: InputObject)
		if touch ~= nil and touch:Ended(input) then
			return
		end
		local held = dragInput
		if held ~= nil and (input == held or (held.UserInputType ~= Enum.UserInputType.Touch and input.UserInputType == held.UserInputType)) then
			dragInput = nil
		end
	end))

	return self
end

return LobbyWalk
