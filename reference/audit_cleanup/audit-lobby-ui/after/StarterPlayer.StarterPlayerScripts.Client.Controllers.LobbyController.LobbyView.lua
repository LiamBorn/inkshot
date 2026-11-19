--!strict
--[[
	LobbyView — the lobby shot (Documentation/WAVE_H.md §3 "lobby camera on their own avatar"): the
	player's avatar (CharacterVisualController display puppet: own avatar, holding the selected loadout's
	primary) idling on a small ink pedestal just outside the running round's arena, framed on the right
	of the screen with the arena behind it (softly blurred), and a slow camera drift. Client-only
	instances (a Workspace folder and a camera depth-of-field effect), removed on Stop.

	CameraController is put in "Scripted" mode while the view runs (this module writes the camera every
	frame) and back to "Follow" on Stop (the caller covers the cut with the ink splatter).
	  view:Start(look)   look = { UserId, CombatantId?, WeaponId?, SkinId?, Color? }
	  view:SetLook(look) rebuilds the avatar when its weapon / skin / colour changed
	  view:SetAvatarVisible(visible)   hides the avatar and pedestal under a screen with its own preview
	  view:Stop()  view:IsActive()  view:GetState()  view:Destroy()
	Composition (stage frame S: the avatar faces the camera along S.LookVector): pure, LobbyView.shot().
	(Chat 38, user requests 2026-10-04)
	  * Three-quarter pose: the avatar rests turned by Tuning.RestYaw, its gun side toward the camera, so the
	    held gun and the backpack both show. (Chat 41) RestYaw is derived from Tuning.RestFacing, the angle
	    between the avatar's facing and the direction to the camera (50 deg, a front three-quarter): the
	    camera sits LookAside studs to the stage's right, which adds atan(LookAside / Distance) ~ 10 deg to
	    the yaw (Chat 38's 55-deg yaw measured 66.8-69.8 deg live: near a profile, the face hidden).
	  * Turning: view:SetTurnEnabled(enabled, buttons?) — a horizontal mouse / one-finger drag that starts on
	    the 3D area (never on a button or other active UI: the engine's processed flag), the gamepad right
	    stick and, with `buttons`, LB / RB turn the avatar (TurnMath: inertia, soft stop, eases back to the
	    rest pose after a while). view:Turn(dx) = a scripted drag (DevBridge).
	  * Own avatar first: while the player's own avatar template has not arrived (the display puppet still
	    shows the Default avatar), the avatar waits on the pedestal in squid form (the loading pose) and
	    turns into the kid with their own avatar as soon as it arrives (AvatarWait at most; later arrivals
	    still refresh it: CharacterVisualController).
	(weapon showroom, 2026-10-08) view:Suspend() / view:Resume(): while the weapon showroom (LobbyController.Showroom)
	is open it owns the camera: Suspend unbinds InkwaveLobbyCamera, disables the InkLobbyDepth blur and ignores drag /
	stick turning (the avatar and pedestal stay as they are); Resume re-binds the camera at the same priority and puts
	the blur back as it was. CameraController stays "Scripted" throughout. Idempotent; a Start while suspended waits
	for Resume to take the camera, a Stop clears the suspension.
]]

local RunService = game:GetService("RunService")
local PerfProbe = require(game:GetService("ReplicatedStorage").Shared.Diagnostics.PerfProbe) -- (2026-11-13, round 4 perf pass) step label for perf captures
local UserInputService = game:GetService("UserInputService")
local Workspace = game:GetService("Workspace")

local TurnMath = require(script.Parent.TurnMath)
-- (2026-11-13, audit Modular) the loaded map's name: Shared.Types.Keys (one owner)
local ACTIVE_MAP: string = (require(game:GetService("ReplicatedStorage").Shared.Types.Keys) :: any).Instances.ActiveMap

local LobbyView = {}

export type Look = {
	UserId: number?,
	CombatantId: number?,
	WeaponId: string?,
	SkinId: string?,
	Color: Color3?,
}

export type Deps = {
	CharacterVisualController: any,
	CameraController: any,
}

export type View = {
	Start: (self: View, look: Look) -> (),
	SetLook: (self: View, look: Look) -> (),
	SetAvatarVisible: (self: View, visible: boolean) -> (),
	SetTurnEnabled: (self: View, enabled: boolean, buttons: boolean?) -> (),
	Turn: (self: View, dx: number) -> (),
	Suspend: (self: View) -> (),
	Resume: (self: View) -> (),
	Stop: (self: View) -> (),
	IsActive: (self: View) -> boolean,
	GetState: (self: View) -> { [string]: any },
	Destroy: (self: View) -> (),
	-- (titles build, helper B2, 2026-10-12) the pedestal puppet for TitleController's lobby title
	GetAvatar: (self: View) -> { Puppet: any, Form: string, Ink: Color3? }?,
}

local DISTANCE = 17
local LOOK_ASIDE = 3.0
-- (Chat 41) the facing-to-camera angle at rest (front three-quarter: face and chest show, gun side nearer)
local REST_FACING = math.rad(50)

LobbyView.Tuning = table.freeze({
	FolderName = "InkLobbyStage",
	EdgeGap = 26, -- studs outside the arena's edge
	Height = 14, -- studs above the arena's floor level (its bounding box bottom + a quarter)
	Fov = 40,
	Distance = DISTANCE, -- camera to avatar: the whole avatar (and tall accessories) with headroom
	CameraHeight = 3.6, -- above the feet
	LookHeight = 2.7, -- the point the camera looks at, above the feet
	LookAside = LOOK_ASIDE, -- studs to the avatar's right: the avatar sits right of the screen centre
	HiddenDrop = 600, -- studs the avatar and pedestal move down while a screen with its own preview shows
	DriftYaw = math.rad(5), -- camera orbit amplitude
	DriftPeriod = 16, -- seconds
	BobAmplitude = 0.25,
	BobPeriod = 7,
	FallbackCenter = Vector3.new(0, 220, 0),
	RenderName = "InkwaveLobbyCamera",
	-- (Chat 38) the resting three-quarter turn (radians, TurnMath sign: the near side toward the camera's
	-- right): the avatar faces toward the screen's right with its gun hand toward the camera, the backpack
	-- showing behind its shoulder. (Chat 41) RestFacing from the camera direction, minus the camera's
	-- LookAside angle: 50 - 10.0 = 40.0 deg (was 55, which faced 65-70 deg away from the camera)
	RestFacing = REST_FACING,
	RestYaw = REST_FACING - math.atan2(LOOK_ASIDE, DISTANCE),
	AvatarWait = 10, -- seconds the squid loading pose waits for the player's own avatar at most
	AvatarCheck = 0.2, -- seconds between checks while waiting
})

local T = LobbyView.Tuning

-- (titles build, helper B2, 2026-10-12; reference/titles/build/CONTRACT.md §5) the running view, for
-- TitleController's pedestal title: LobbyView.current():GetAvatar()
local currentView: View? = nil
function LobbyView.current(): View?
	return currentView
end

-- (Chat 38) The avatar's stand at a turn: the stage turned about its up axis (TurnMath's yaw).
function LobbyView.facing(stand: CFrame, yaw: number): CFrame
	return stand * CFrame.Angles(0, yaw, 0)
end

-- (Chat 38) Squid loading pose or kid: the kid shows once the own avatar is there or the wait is over.
function LobbyView.showKid(selection: string?, waited: number): boolean
	return selection == "Own" or waited >= T.AvatarWait
end

-- The avatar's stage frame next to an arena box (cf, size); nil box = the fallback spot in the sky.
function LobbyView.stageFrame(boxFrame: CFrame?, boxSize: Vector3?): CFrame
	if boxFrame == nil or boxSize == nil then
		return CFrame.lookAt(T.FallbackCenter, T.FallbackCenter + Vector3.new(0, 0, 1))
	end
	local center = boxFrame.Position
	-- the -Z edge of the arena (world axes), outside it, a little above its lower part
	local floor = center.Y - boxSize.Y / 2 + boxSize.Y * 0.25
	local position = Vector3.new(center.X, floor + T.Height, center.Z - boxSize.Z / 2 - T.EdgeGap)
	-- the avatar faces away from the arena (toward the camera); the arena is behind it
	return CFrame.lookAt(position, position + Vector3.new(0, 0, -1))
end

-- The camera pose for a stage frame at time t (seconds): orbit drift and a slow bob.
function LobbyView.shot(stage: CFrame, t: number): CFrame
	local yaw = math.sin(t * 2 * math.pi / T.DriftPeriod) * T.DriftYaw
	local bob = math.sin(t * 2 * math.pi / T.BobPeriod) * T.BobAmplitude
	local target = stage.Position + stage.UpVector * T.LookHeight + stage.RightVector * T.LookAside
	local orbit = CFrame.fromAxisAngle(Vector3.yAxis, yaw)
	local offset = orbit:VectorToWorldSpace(stage.LookVector * T.Distance)
	local position = stage.Position + offset + stage.UpVector * (T.CameraHeight + bob) + stage.RightVector * T.LookAside
	return CFrame.lookAt(position, target)
end

local function arenaBox(): (CFrame?, Vector3?)
	local map = Workspace:FindFirstChild(ACTIVE_MAP)
	if map ~= nil and map:IsA("Model") then
		local ok, frame, size = pcall(function(): (CFrame, Vector3)
			return map:GetBoundingBox()
		end)
		if ok and size.Magnitude > 1 then
			return frame, size
		end
	end
	return nil, nil
end

-- A dark pedestal with a thin ink ring: the base, the ink disc just under its top, the top disc inset.
local BASE_OFFSET = CFrame.new(0, -0.55, 0) * CFrame.Angles(0, 0, math.rad(90))
local RIM_OFFSET = CFrame.new(0, -0.1, 0) * CFrame.Angles(0, 0, math.rad(90))
local TOP_OFFSET = CFrame.new(0, -0.04, 0) * CFrame.Angles(0, 0, math.rad(90))
local PEDESTAL_DARK = Color3.fromRGB(30, 26, 44)

local function pedestal(folder: Instance, stage: CFrame, color: Color3): (BasePart, BasePart, BasePart)
	local function disc(name: string, height: number, diameter: number, offset: CFrame, partColor: Color3): BasePart
		local part = Instance.new("Part")
		part.Name = name
		part.Shape = Enum.PartType.Cylinder
		part.Size = Vector3.new(height, diameter, diameter)
		part.CFrame = stage * offset
		part.Material = Enum.Material.SmoothPlastic
		part.Color = partColor
		part.Anchored = true
		part.CanCollide = false
		part.CanQuery = false
		part.CanTouch = false
		part.CastShadow = false
		part.Parent = folder
		return part
	end
	local base = disc("Pedestal", 1.0, 6.2, BASE_OFFSET, PEDESTAL_DARK)
	local rim = disc("InkRim", 0.14, 6.6, RIM_OFFSET, color)
	local top = disc("PedestalTop", 0.12, 5.8, TOP_OFFSET, PEDESTAL_DARK)
	return base, rim, top
end

function LobbyView.new(deps: Deps): View
	local active = false
	local folder: Folder? = nil
	local rim: BasePart? = nil
	local base: BasePart? = nil
	local top: BasePart? = nil
	local avatarVisible = true
	local mapRef: Instance? = nil
	local checkAt = 0
	local puppet: any = nil
	local look: Look = {}
	local stage = CFrame.identity
	local startedAt = os.clock()
	local depth: DepthOfFieldEffect? = nil
	local bound = false
	local self = {} :: View
	-- (Chat 38) turning and the own-avatar wait
	local turn = TurnMath.new(T.RestYaw)
	local turnEnabled = false
	local turnButtons = false
	local pointer: InputObject? = nil
	local lastX = 0
	local lastTime = os.clock()
	local lastStep = os.clock()
	local appliedYaw: number? = nil
	local loading = false
	local waitStart = os.clock()
	local checkAvatarAt = 0
	local connections: { RBXScriptConnection } = {}
	-- (weapon showroom, 2026-10-08) the showroom has the camera: no camera binding, no blur, no turning
	local suspended = false
	local depthEnabled = true -- the blur's Enabled when Suspend found it

	-- where the avatar and pedestal stand: the stage, or far below it while hidden
	local function standing(): CFrame
		return if avatarVisible then stage else stage - Vector3.new(0, T.HiddenDrop, 0)
	end

	-- the avatar's own stand: turned by the current yaw
	local function avatarFrame(): CFrame
		return LobbyView.facing(standing(), turn.Yaw)
	end

	local function selectionOf(current: any): string?
		if current == nil or type(current.GetSelection) ~= "function" then
			return nil
		end
		local ok, selection = pcall(current.GetSelection, current)
		return if ok and type(selection) == "string" then selection else nil
	end

	local function setForm(current: any, form: string)
		pcall(function()
			current:SetForm(form)
		end)
	end

	local function sameLook(a: Look, b: Look): boolean
		return a.UserId == b.UserId
			and a.CombatantId == b.CombatantId
			and a.WeaponId == b.WeaponId
			and a.SkinId == b.SkinId
	end

	local function destroyPuppet()
		if puppet ~= nil then
			pcall(function()
				puppet:Destroy()
			end)
			puppet = nil
		end
	end

	local function buildPuppet()
		destroyPuppet()
		local parent = folder
		if parent == nil then
			return
		end
		local options: { [string]: any } = {
			CFrame = avatarFrame(),
			UserId = look.UserId,
			CombatantId = look.CombatantId,
			WeaponId = look.WeaponId, -- held with both model halves (Chat 32's Puppet), the backpack comes with it
			Skin = look.SkinId,
			Color = look.Color,
			Emote = "None",
			Parent = parent,
		}
		local ok, result = pcall(function(): any
			return deps.CharacterVisualController:CreateDisplayPuppet(options :: any)
		end)
		if ok then
			puppet = result
			appliedYaw = turn.Yaw
			-- (Chat 38) never the Default avatar for the player: the squid loading pose until their own
			-- avatar is there (the wait counts from the lobby's start, not per rebuild)
			loading = not LobbyView.showKid(selectionOf(result), os.clock() - waitStart)
			if loading then
				setForm(result, "Squid")
			end
		else
			warn("[LobbyView] display puppet failed: " .. tostring(result))
		end
	end

	-- the stage follows the running round's arena (a new map loads under the lobby)
	local function place()
		local boxFrame, boxSize = arenaBox()
		mapRef = Workspace:FindFirstChild(ACTIVE_MAP)
		stage = LobbyView.stageFrame(boxFrame, boxSize)
		local at = standing()
		if base ~= nil then
			(base :: BasePart).CFrame = at * BASE_OFFSET
		end
		if rim ~= nil then
			(rim :: BasePart).CFrame = at * RIM_OFFSET
		end
		if top ~= nil then
			(top :: BasePart).CFrame = at * TOP_OFFSET
		end
		if puppet ~= nil then
			appliedYaw = turn.Yaw
			local frame = avatarFrame()
			pcall(function()
				puppet:SetCFrame(frame)
			end)
		end
	end

	-- (Chat 38) the gamepad turns the avatar while turning is on: right stick x, or LB / RB when allowed
	local function readPad(dt: number): boolean
		if not UserInputService.GamepadEnabled then
			return false
		end
		local stickX = 0
		for _, input in UserInputService:GetGamepadState(Enum.UserInputType.Gamepad1) do
			if input.KeyCode == Enum.KeyCode.Thumbstick2 then
				stickX = input.Position.X
				break
			end
		end
		if TurnMath.stick(turn, stickX, dt) then
			return true
		end
		if turnButtons then
			local left = UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonL1)
			local right = UserInputService:IsGamepadButtonDown(Enum.UserInputType.Gamepad1, Enum.KeyCode.ButtonR1)
			return TurnMath.buttons(turn, left, right, dt)
		end
		return false
	end

	-- (Chat 38) turning, the yaw on the avatar, the own-avatar wait
	local function stepAvatar(now: number)
		local dt = math.clamp(now - lastStep, 0, 0.1)
		lastStep = now
		local held = turnEnabled and avatarVisible and pointer == nil and readPad(dt)
		if not held then
			TurnMath.step(turn, dt)
		end
		local current = puppet
		if current == nil then
			return
		end
		if appliedYaw ~= turn.Yaw then
			appliedYaw = turn.Yaw
			local frame = avatarFrame()
			pcall(function()
				current:SetCFrame(frame)
			end)
		end
		if loading and now >= checkAvatarAt then
			checkAvatarAt = now + T.AvatarCheck
			if LobbyView.showKid(selectionOf(current), now - waitStart) then
				loading = false
				setForm(current, "Kid")
			end
		end
	end

	local function step()
		if not active then
			return
		end
		local now = os.clock()
		if now >= checkAt then
			checkAt = now + 1
			if Workspace:FindFirstChild(ACTIVE_MAP) ~= mapRef then
				place()
			end
		end
		stepAvatar(now)
		local camera = Workspace.CurrentCamera
		if camera == nil then
			return
		end
		camera.CameraType = Enum.CameraType.Scriptable
		camera.FieldOfView = T.Fov
		camera.CFrame = LobbyView.shot(stage, os.clock() - startedAt)
	end

	function self.Start(_self: View, newLook: Look)
		if active then
			self:SetLook(newLook)
			return
		end
		look = table.clone(newLook)
		active = true
		currentView = self -- (titles build, 2026-10-12)
		startedAt = os.clock()
		-- (Chat 38) every lobby entry starts at the three-quarter pose; the own-avatar wait starts now
		turn = TurnMath.new(T.RestYaw)
		pointer = nil
		lastStep = startedAt
		waitStart = startedAt
		checkAvatarAt = 0
		local created = Instance.new("Folder")
		created.Name = T.FolderName
		created.Parent = Workspace
		folder = created
		place()
		base, rim, top = pedestal(created, standing(), look.Color or Color3.fromRGB(178, 240, 44))
		buildPuppet()
		local camera = Workspace.CurrentCamera
		if camera ~= nil then
			local effect = Instance.new("DepthOfFieldEffect")
			effect.Name = "InkLobbyDepth"
			effect.FocusDistance = T.Distance
			effect.InFocusRadius = 9
			effect.NearIntensity = 0
			effect.FarIntensity = 0.45
			effect.Enabled = not suspended
			effect.Parent = camera
			depth = effect
			depthEnabled = true
		end
		pcall(function()
			deps.CameraController:SetMode("Scripted")
		end)
		if suspended then
			return -- (weapon showroom) Resume binds the camera
		end
		if not bound then
			RunService:BindToRenderStep(T.RenderName, Enum.RenderPriority.Camera.Value + 2, PerfProbe.Wrap("LobbyView", step))
			bound = true
		end
		step()
	end

	function self.SetLook(_self: View, newLook: Look)
		local before = look
		look = table.clone(newLook)
		if not active then
			return
		end
		local color = newLook.Color
		if color ~= nil and rim ~= nil then
			(rim :: BasePart).Color = color
		end
		if not sameLook(before, newLook) or puppet == nil then
			buildPuppet()
		elseif color ~= nil and puppet ~= nil then
			pcall(function()
				puppet:SetColor(color)
			end)
		end
	end

	function self.SetAvatarVisible(_self: View, visible: boolean)
		if avatarVisible == visible then
			return
		end
		avatarVisible = visible
		if not visible and pointer ~= nil then
			pointer = nil
			TurnMath.release(turn)
		end
		if active then
			place()
		end
	end

	-- (Chat 38) turning on / off (LobbyController: lobby and loadout screens, no menu, not deploying);
	-- `buttons` also lets LB / RB turn it (screens where they do nothing else)
	function self.SetTurnEnabled(_self: View, enabled: boolean, buttons: boolean?)
		turnEnabled = enabled
		turnButtons = enabled and buttons == true
		if not enabled and pointer ~= nil then
			pointer = nil
			TurnMath.release(turn)
		end
	end

	-- (weapon showroom, 2026-10-08) the showroom takes the camera: unbind it, switch the blur off, stop turning
	function self.Suspend(_self: View)
		if suspended then
			return
		end
		suspended = true
		if pointer ~= nil then
			pointer = nil
			TurnMath.release(turn)
		end
		if bound then
			RunService:UnbindFromRenderStep(T.RenderName)
			bound = false
		end
		local effect = depth
		if effect ~= nil then
			depthEnabled = effect.Enabled
			effect.Enabled = false
		end
	end

	-- (weapon showroom, 2026-10-08) the lobby camera and blur back exactly as Suspend found them
	function self.Resume(_self: View)
		if not suspended then
			return
		end
		suspended = false
		if not active then
			return
		end
		local effect = depth
		if effect ~= nil then
			effect.Enabled = depthEnabled
		end
		lastStep = os.clock() -- no turning catch-up for the suspended time
		if not bound then
			RunService:BindToRenderStep(T.RenderName, Enum.RenderPriority.Camera.Value + 2, PerfProbe.Wrap("LobbyView", step))
			bound = true
		end
		step()
	end

	-- (Chat 38) a scripted horizontal drag of dx pixels (DevBridge, specs)
	function self.Turn(_self: View, dx: number)
		TurnMath.grab(turn)
		TurnMath.drag(turn, dx, 1 / 60)
		TurnMath.release(turn)
	end

	function self.Stop(_self: View)
		suspended = false -- (weapon showroom) a stopped view has nothing to resume
		if not active then
			return
		end
		active = false
		if currentView == self then
			currentView = nil -- (titles build, 2026-10-12)
		end
		pointer = nil
		loading = false
		if bound then
			RunService:UnbindFromRenderStep(T.RenderName)
			bound = false
		end
		destroyPuppet()
		local effect = depth
		if effect ~= nil then
			effect:Destroy()
			depth = nil
		end
		local created = folder
		if created ~= nil then
			created:Destroy()
			folder = nil
			rim = nil
			base = nil
			top = nil
		end
		pcall(function()
			deps.CameraController:SetMode("Follow")
		end)
	end

	-- (titles build, helper B2, 2026-10-12) the pedestal puppet while it shows (not hidden under a screen, not while
	-- the weapon showroom has the camera): the DisplayPuppet, its form ("Squid" in the loading pose) and the ink
	function self.GetAvatar(_self: View): { Puppet: any, Form: string, Ink: Color3? }?
		if not active or suspended or not avatarVisible or puppet == nil then
			return nil
		end
		return { Puppet = puppet, Form = if loading then "Squid" else "Kid", Ink = look.Color }
	end

	function self.IsActive(_self: View): boolean
		return active
	end

	function self.GetState(_self: View): { [string]: any }
		return {
			Active = active,
			Stage = if active then tostring(stage.Position) else nil,
			Puppet = puppet ~= nil,
			AvatarVisible = avatarVisible,
			WeaponId = look.WeaponId,
			SkinId = look.SkinId,
			-- (Chat 38)
			Yaw = math.deg(turn.Yaw),
			RestYaw = math.deg(turn.Rest),
			TurnVelocity = turn.Velocity,
			Dragging = turn.Dragging,
			TurnEnabled = turnEnabled,
			TurnButtons = turnButtons,
			Loading = loading,
			Selection = selectionOf(puppet),
			Suspended = suspended, -- (weapon showroom, 2026-10-08)
			CameraBound = bound,
		}
	end

	function self.Destroy(_self: View)
		self:Stop()
		for _, connection in connections do
			connection:Disconnect()
		end
		table.clear(connections)
	end

	-- (Chat 38) Drag to turn: a mouse / one-finger press that starts on the 3D area. `processed` is the
	-- engine's flag for input a GUI took (buttons, scrolling frames, other active UI): such presses never
	-- turn the avatar, so buttons and scrolling work as before.
	local POINTERS: { [Enum.UserInputType]: boolean } = {
		[Enum.UserInputType.MouseButton1] = true,
		[Enum.UserInputType.Touch] = true,
	}
	table.insert(connections, UserInputService.InputBegan:Connect(function(input: InputObject, processed: boolean)
		if processed or not active or suspended or not turnEnabled or not avatarVisible or pointer ~= nil then
			return
		end
		if not POINTERS[input.UserInputType] then
			return
		end
		pointer = input
		lastX = input.Position.X
		lastTime = os.clock()
		TurnMath.grab(turn)
	end))
	table.insert(connections, UserInputService.InputChanged:Connect(function(input: InputObject)
		local held = pointer
		if held == nil then
			return
		end
		local matches = (held.UserInputType == Enum.UserInputType.MouseButton1 and input.UserInputType == Enum.UserInputType.MouseMovement)
			or (held.UserInputType == Enum.UserInputType.Touch and input == held)
		if not matches then
			return
		end
		local now = os.clock()
		TurnMath.drag(turn, input.Position.X - lastX, now - lastTime)
		lastX = input.Position.X
		lastTime = now
	end))
	table.insert(connections, UserInputService.InputEnded:Connect(function(input: InputObject)
		local held = pointer
		local mouseUp = held ~= nil
			and held.UserInputType == Enum.UserInputType.MouseButton1
			and input.UserInputType == Enum.UserInputType.MouseButton1
		if held ~= nil and (input == held or mouseUp) then
			pointer = nil
			TurnMath.release(turn)
		end
	end))

	return self
end

return LobbyView
