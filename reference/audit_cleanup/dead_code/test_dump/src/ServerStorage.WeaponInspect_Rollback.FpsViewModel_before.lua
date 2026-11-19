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
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CameraConfig = require(ReplicatedStorage.Shared.Config.CameraConfig)
local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)
local MathUtil = require(ReplicatedStorage.Shared.Utilities.MathUtil)

local FIRST = CameraConfig.FirstPerson
local GUN = FIRST.Gun
local VIEW = FIRST.ViewModel
local MUZZLE_SHOT = ShotVfxConfig.MuzzleShot -- (2026-11-05) the arsenal guns' measured barrels (GunYaw, Tips)
local TAU = 2 * math.pi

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
	FieldOfView: number, -- the camera's vertical FOV this frame
	ReloadEndsAt: number?, -- the running reload's end (Workspace:GetServerTimeNow clock), nil = none
	Now: number, -- Workspace:GetServerTimeNow()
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
}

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
		_recoil: Vector2,
		_recoilZoom: number,
		_hideHeld: boolean,
		_heldHidden: { BasePart },
		_random: Random,
		_stats: { Draws: number, Shots: number, Reloads: number, Cues: number, Steps: number },
		_shield: { Rig: Rig, Parts: { BasePart } }?, -- (2026-11-07) the spawn-protection coat on the shown rig (SetShield)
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
		_recoil = Vector2.zero,
		_recoilZoom = 0,
		_hideHeld = false,
		_heldHidden = {},
		_random = (options and options.Random) or Random.new(),
		_stats = { Draws = 0, Shots = 0, Reloads = 0, Cues = 0, Steps = 0 },
		_shield = nil,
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
function FpsViewModel._draw(self: ViewModel, rig: Rig)
	local parentOf = self._options.Parent or defaultParent
	rig.Model.Parent = parentOf()
	stopAll(rig)
	local idle = rig.Tracks.Idle
	if idle ~= nil then
		idle:Play()
	end
	local equip = rig.Tracks.Equip
	if equip ~= nil then
		equip:Play(0)
	end
	self._reloading = false
	self._stats.Draws += 1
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
	self._shown = false
	self._weaponId = nil
	self._reloading = false
	self._zoom = 0
	self._pull = 0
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
function FpsViewModel.OnShot(self: ViewModel)
	local rig = self._rig
	if rig == nil or not self._shown then
		return
	end
	self._stats.Shots += 1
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
		self:_draw(rig) -- entering first person, a respawn, out of squid form, a gun swap: the template's equip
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
	position += bobOffset * (1 - VIEW.BobZoomCut * smoothstep(self._zoom))
	local need = -(position.Z + gripRest.Position.Z) + input.Length + GUN.WallGap
	local clearance = input.Clearance
	local wantPull = if clearance ~= nil then math.clamp(need - clearance, 0, GUN.PullMax) else 0
	self._pull = MathUtil.damp(self._pull, wantPull, GUN.PullRate, dt)
	position += Vector3.new(0, 0, self._pull)

	local root = input.Camera * CFrame.new(position)
	local inspect = input.Inspect
	if inspect ~= nil then
		-- the inspect / melee swing turns the hands and gun about the gun's middle (ViewGun's Inspect, on the rig)
		local center = input.Center or Vector3.zero
		local turn = CFrame.new(inspect.Position + center) * inspect.Rotation * CFrame.new(-center)
		root = root * gripRest * turn * gripRest:Inverse()
	end
	rig.Model:PivotTo(root)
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
		Playing = tracks,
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
