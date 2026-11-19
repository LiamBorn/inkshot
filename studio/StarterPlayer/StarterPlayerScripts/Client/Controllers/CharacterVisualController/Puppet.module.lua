--!strict
--!native
--[[
	Puppet — one pooled visual character, animated by a PuppetAnimator and moved with
	workspace:BulkMoveTo by the controller:
	  * kid form = the combatant's own Roblox avatar (AvatarKid: a clone of its template, posed by
	    KidPoser through AvatarRig) wearing the gear (GearRig: ink tank on the back showing
	    Ink / MaxInk, placeholder weapon in the right hand);
	  * the equipped weapon's real model (SetWeaponModel: a clone of ReplicatedStorage.WeaponModels.<id>,
	    the Ivory arsenal guns) rides the placeholder's grip and replaces it while it is held;
	  * squid form = the code-built squid rig; the swim mound over a submerged squid.

	Owner: Chat 18 (puppet), Chat 18B (avatars). The squid, gear, mound and highlights are built once
	and pooled; the avatar clone is swapped per combatant (SetTemplate) through an avatar cache. Per
	frame: CFrame maths plus property writes only when something changed (visibility, colour, fill).
	Avatars are never mesh-scaled: squash/stretch is a pose (KidPoser), presence (transform gesture,
	spawn pop) sinks a grounded avatar into the ground instead of shrinking it.
	One Highlight per puppet ("Accent") draws the team outline, the special-ready glow and the
	spawn-protection flash; the local swimmer's squid gets the AlwaysOnTop ghost Highlight instead.
	During a match the outline follows the puppet's Relation (TeamOutline.style, wave H rules, Chat
	36): enemies red and occluded, with a brief solid red fill when the local player hits them;
	teammates a green outline drawn through the map only while AllyHidden (TeamOutline/Tracker), no
	outline while they are in view; the local player none. HighlightAllowed (the Highlight budget)
	switches the Accent off for far puppets when more than TeamOutline.MaxHighlights want one.
	Wave H (Chat 32): SetWeaponModel(itemId, skin) holds the whole model (its `Ivory` and `Dark` MeshParts
	are the two halves of one gun; since the weapon showroom, 2026-10-08, it wears `skin`'s look through
	Shared/Weapons/SkinLook); SetBackpack(template, skin) wears a
	scaled clone of the ink backpack (CharacterVisualConfig.Backpack) instead of the code-built tank:
	its 4 parts moved with the BulkMoveTo, the liquid tinted with the ink and resized with the tank fill
	(only when it changes).
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local CharacterRig = require(ReplicatedStorage.Shared.Movement.CharacterRig)
local CharacterState = require(ReplicatedStorage.Shared.Types.CharacterState)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig)
local AvatarRig = require(ReplicatedStorage.Shared.Characters.AvatarRig)
local GearRig = require(ReplicatedStorage.Shared.Characters.GearRig)
local InspectConfig = require(ReplicatedStorage.Shared.Config.InspectConfig)
local InspectShow = require(ReplicatedStorage.Shared.Characters.InspectShow) -- (2026-11-10, weapon inspect build)
local KidPoser = require(ReplicatedStorage.Shared.Characters.KidPoser)
local KidRig = require(ReplicatedStorage.Shared.Characters.KidRig)
local PuppetAnimator = require(ReplicatedStorage.Shared.Characters.PuppetAnimator)
local RigBuilder = require(ReplicatedStorage.Shared.Characters.RigBuilder)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local RigSolver = require(ReplicatedStorage.Shared.Characters.RigSolver)
local SkinLook = require(ReplicatedStorage.Shared.Weapons.SkinLook)
local SquidPoser = require(ReplicatedStorage.Shared.Characters.SquidPoser)
local SquidRig = require(ReplicatedStorage.Shared.Characters.SquidRig)

local AvatarKid = require(script.Parent.AvatarKid)
local TeamOutline = require(script.Parent.TeamOutline)

type BuiltRig = RigBuilder.BuiltRig
type Pose = RigSolver.Pose
type PuppetAnimator = PuppetAnimator.PuppetAnimator
type AvatarKid = AvatarKid.AvatarKid

export type FormMode = "Hidden" | "Shown" | "Ghost" | "NoEyes"

export type FrameContext = {
	CameraPosition: Vector3,
	QualityScale: number,
	Parts: { BasePart },
	CFrames: { CFrame },
	Count: number,
	-- (Chat 37, optional) the camera's view cone: puppets outside it are posed at Lod.OffscreenInterval
	CameraLook: Vector3?,
	CosLimit: number?,
	Crowded: boolean?, -- (Chat 37) more than Lod.CrowdThreshold puppets: mid-distance poses at Lod.CrowdMidInterval
}

-- Where avatar clones come from and go back to (AvatarKid.newCache in the controller).
export type AvatarProvider = {
	Acquire: (self: any, template: Model) -> AvatarKid?,
	Release: (self: any, avatar: AvatarKid) -> (),
}

local COLORS = CharacterVisualConfig.Colors
local VIS = CharacterVisualConfig.Visibility
local SPAWN = CharacterVisualConfig.Spawn
local LOD = CharacterVisualConfig.Lod
local SQUID = CharacterVisualConfig.Squid
local AVATAR = CharacterVisualConfig.Avatar
local OUTLINE = CharacterVisualConfig.TeamOutline
local BACKPACK = CharacterVisualConfig.Backpack
local SUPPORT = CharacterVisualConfig.Kid.Support -- (2026-10-11) the free hand on the held gun
local SHOW_CHEST = InspectConfig.Showcase.Chest -- (2026-11-10, weapon inspect build) the Showcase inspect's chest hold
local SHOW_REACH = 0.97 -- a jointed arm holds the gun at most this share of its length away (further out it would let go)
local CARRY_POLE = CharacterVisualConfig.Kid.RightPole -- (2026-10-11) the gun hand's elbow in the carry
local WALL_STATE = CharacterState.Id.SquidWallSwimming
-- (2026-11-11, third-person polish; CharacterVisualConfig.Polish.Recoil, reference/tps_polish) the body's recoil:
-- nil while that part is off or the section is missing
local RECOIL = (function(): any
	local polish = (CharacterVisualConfig :: any).Polish
	local recoil = if polish ~= nil then polish.Recoil else nil
	return if recoil ~= nil and recoil.Enabled == true then recoil else nil
end)()
-- Wave H: the skin id when none is set (WeaponSlots.DefaultSkin): the models as authored.
local DEFAULT_SKIN = "Default"
local DISPLAY_FEET_OFFSET = 2.9 -- display puppets stand on an imaginary root this far above the feet
-- ReplicatedStorage.<this>.<WeaponId>: weapon models (PrimaryPart "Grip" at the palm, -Z = barrel
-- forward, +Y = top, Grip.Muzzle at the barrel tip), built from Workspace.Ivory_Arsenal_Library.
local WEAPON_MODELS_FOLDER = "WeaponModels"
local TAU = 2 * math.pi
-- (2026-10-11) the eight corners of a unit box (the held gun's box centre)
local BOX_CORNERS = table.freeze({
	Vector3.new(-1, -1, -1),
	Vector3.new(-1, -1, 1),
	Vector3.new(-1, 1, -1),
	Vector3.new(-1, 1, 1),
	Vector3.new(1, -1, -1),
	Vector3.new(1, -1, 1),
	Vector3.new(1, 1, -1),
	Vector3.new(1, 1, 1),
})

local Puppet = {}
Puppet.__index = Puppet

export type Puppet = typeof(setmetatable(
	{} :: {
		Model: Model,
		Squid: BuiltRig,
		Tank: BuiltRig,
		Weapon: BuiltRig,
		Mound: BasePart,
		MoundMesh: SpecialMesh,
		Animator: PuppetAnimator,
		Avatar: AvatarKid?, -- the kid form (nil until a template is set)
		Template: Model?,
		-- binding inputs, written by the controller
		CombatantId: number,
		Root: BasePart?,
		Character: Model?,
		StateId: number,
		IsLocal: boolean,
		-- (2026-10-10) the local puppet while the camera is in first person: the kid is hidden from its own
		-- camera but still posed, so the held gun's Muzzle and the HeadTop / Chest attachments follow the body
		FirstPersonHidden: boolean,
		-- (2026-10-11) the controller turns the held gun on top of the hand (the showroom's gun pose): the free hand
		-- lets go of it
		GunOffsetHeld: boolean,
		AimYaw: number?,
		AimPitch: number?,
		FlightProgress: number?, -- (Chat 28) super-jump flight progress 0..1 (kid form from 82 %)
		Anchor: CFrame?, -- display puppets: feet CFrame instead of a gameplay root
		InkColor: Color3,
		Culled: boolean,
		WeaponHidden: boolean, -- hide the placeholder weapon (a real weapon model is attached)
		WeaponModelId: string?, -- the weapon whose model is held (SetWeaponModel)
		WeaponSkin: string?, -- wave H: the skin id of the held model (drawn by SkinLook, weapon showroom)
		Relation: TeamOutline.Relation, -- team outline style (SetRelation)
		BackpackSkin: string?, -- wave H: the worn backpack's skin id (nil = the code-built tank)
		AllyHidden: boolean, -- (Chat 36) a teammate hidden from the camera: outlined (TeamOutline/Tracker)
		HighlightAllowed: boolean, -- (Chat 36) the Highlight budget lets this puppet use its Accent
		AccentWanted: boolean, -- (Chat 36) the Accent was wanted at the last Step (before the budget)
		-- private
		_outline: TeamOutline.Palette, -- outline colours (normal or colour-blind)
		_provider: AvatarProvider,
		_input: PuppetAnimator.Input,
		_kidPose: Pose,
		_squidPose: Pose,
		_squidBones: { CFrame },
		_squidParts: { CFrame },
		_squidVisible: { boolean },
		_squidMeshScales: { Vector3 },
		_squidMeshBase: { [number]: Vector3 },
		_tankPose: Pose,
		_tankBones: { CFrame },
		_tankParts: { CFrame },
		_tankMeshScales: { Vector3 },
		_tankMeshBase: { [number]: Vector3 },
		_weaponPose: Pose,
		_weaponBones: { CFrame },
		_weaponParts: { CFrame },
		_weaponMeshScales: { Vector3 },
		_weaponMeshBase: { [number]: Vector3 },
		_placeAll: { boolean },
		_gun: Model?, -- the held weapon model (SetWeaponModel)
		_gunParts: { BasePart },
		_gunOffsets: { CFrame }, -- each part relative to the grip
		_gunMuzzle: Attachment?,
		_gunCenter: Vector3, -- (2026-10-11) the visible parts' box centre relative to the grip
		_gunSupport: Vector3?, -- (2026-10-11) where the free hand holds it, relative to the grip (nil: it doesn't)
		_eyeHidden: boolean, -- (2026-10-10) first person this step: the held gun is placed by PlaceViewGun, not the hand
		_gunShown: boolean,
		-- wave H: the worn backpack (SetBackpack)
		_pack: Model?,
		_packTemplate: Model?,
		_packParts: { BasePart },
		_packOffsets: { CFrame }, -- each part relative to the pack frame on the back
		_packLiquid: BasePart?,
		_packLiquidSize: Vector3, -- the liquid part's full (scaled) size
		_packLiquidOffset: CFrame, -- ... and its centre at a full tank
		_packLiquidIndex: number,
		_packFill: number,
		_packShown: boolean,
		_packDepth: number, -- the worn pack's depth (studs)
		_kidMode: FormMode,
		_kidDirty: boolean,
		_squidMode: FormMode,
		_detail: boolean,
		_moundShown: boolean,
		_moundLength: number,
		_poseCountdown: number,
		_poseDirty: boolean,
		_offscreen: boolean, -- (Chat 37) outside the camera's view cone at the last step
		_ghost: Highlight?,
		_accent: Highlight?,
		_accentTarget: Instance?,
		_accentFill: string,
		_accentStyle: string,
		_hitT: number,
		_raycastParams: RaycastParams,
		_specialReady: boolean,
		_fill: number,
		_tankInkIndex: number,
		_headTop: Attachment,
		_chest: Attachment,
		_time: number,
	},
	Puppet
))

local function basePalette(): RigBuilder.Palette
	return {
		Ink = COLORS.Neutral,
		InkDark = COLORS.Neutral,
		InkLight = COLORS.Neutral,
		Dark = COLORS.Dark,
		EyeWhite = COLORS.EyeWhite,
		Pupil = COLORS.Pupil,
		Glass = COLORS.Glass,
		Metal = COLORS.Metal,
		MetalDark = COLORS.MetalDark,
	}
end

local function lighten(color: Color3, amount: number): Color3
	return color:Lerp(Color3.new(1, 1, 1), amount)
end

local function darken(color: Color3, factor: number): Color3
	return Color3.new(color.R * factor, color.G * factor, color.B * factor)
end

local function setAllHidden(built: BuiltRig, visible: { boolean }?)
	for index, part in built.Parts do
		part.LocalTransparencyModifier = 1
		if visible then
			visible[index] = false
		end
	end
end

-- Writes LocalTransparencyModifier for a form mode and records which parts must be placed.
local function applyFormMode(built: BuiltRig, mode: FormMode, detail: boolean, visible: { boolean }?, hideAll: boolean?)
	if mode == "Hidden" or hideAll then
		setAllHidden(built, visible)
		return
	end
	local ghost = mode == "Ghost"
	local isDetail: { [number]: boolean } = {}
	for _, index in built.DetailParts do
		isDetail[index] = true
	end
	local isEye: { [number]: boolean } = {}
	if mode == "NoEyes" then
		for _, index in built.EyeParts do
			isEye[index] = true
		end
	end
	for index, part in built.Parts do
		local show = not isEye[index] and (ghost or detail or not isDetail[index])
		-- Ghost parts stay opaque: they sit under the ink surface (occluded) and a Highlight only
		-- renders parts whose LocalTransparencyModifier is 0; its fill supplies the translucency.
		part.LocalTransparencyModifier = if show then 0 else 1
		part.CastShadow = show and not ghost and (built.Spec.Parts[index].Shadow ~= false)
		if visible then
			visible[index] = show
		end
	end
end

local defaultProvider: AvatarProvider = {
	Acquire = function(_self: any, template: Model): AvatarKid?
		local avatar = AvatarKid.new(template)
		return avatar
	end,
	Release = function(_self: any, avatar: AvatarKid)
		avatar:Destroy()
	end,
}

-- Distance from a gameplay root's centre down to the feet (ARCHITECTURE §9: the root is a Ball
-- collider hovering CharacterRig.GetFeetOffset() above the feet; other roots stand on their bottom).
function Puppet.feetOffsetOf(root: BasePart): number
	if root:IsA("Part") and root.Shape == Enum.PartType.Ball then
		return CharacterRig.GetFeetOffset()
	end
	return root.Size.Y * 0.5
end

function Puppet.new(provider: AvatarProvider?): Puppet
	local self = setmetatable({}, Puppet) :: any
	local palette = basePalette()
	local model = Instance.new("Model")
	model.Name = RigContract.ModelNames.Puppet
	self.Model = model
	self._provider = provider or defaultProvider

	self.Squid = RigBuilder.build(SquidRig.Spec, palette)
	self.Squid.Model.Parent = model
	self.Tank = RigBuilder.build(GearRig.Tank, palette)
	self.Tank.Model.Name = "Tank"
	self.Tank.Model.Parent = model
	self.Weapon = RigBuilder.build(GearRig.Weapon, palette)
	self.Weapon.Model.Name = "Weapon"
	self.Weapon.Model.Parent = model

	local mound = Instance.new("Part")
	mound.Name = RigContract.ModelNames.Mound
	mound.Size = Vector3.new(VIS.MoundWidth, VIS.MoundHeight, VIS.MoundBaseLength)
	mound.Anchored = true
	mound.CanCollide = false
	mound.CanQuery = false
	mound.CanTouch = false
	mound.CastShadow = false
	mound.Massless = true
	mound.Material = Enum.Material.SmoothPlastic
	mound.Reflectance = VIS.MoundReflectance
	mound.Transparency = VIS.MoundTransparency
	mound.LocalTransparencyModifier = 1
	local moundMesh = Instance.new("SpecialMesh")
	moundMesh.MeshType = Enum.MeshType.Sphere
	moundMesh.Parent = mound
	mound.Parent = model
	self.Mound = mound
	self.MoundMesh = moundMesh

	-- HeadTop / Chest belong to the puppet (other systems may hold them); they are re-parented to
	-- the current avatar's Head / UpperTorso and wait on the tank while no avatar is attached.
	local glass = self.Tank.Parts[self.Tank.PartIndex.TankGlass]
	local headTop = Instance.new("Attachment")
	headTop.Name = RigContract.Attachments.HeadTop
	headTop.Parent = glass
	self._headTop = headTop
	local chest = Instance.new("Attachment")
	chest.Name = RigContract.Attachments.Chest
	chest.Parent = glass
	self._chest = chest

	self.Animator = PuppetAnimator.new()
	self.Avatar = nil
	self.Template = nil
	self.CombatantId = 0
	self.Root = nil
	self.Character = nil
	self.StateId = CharacterState.Id.None
	self.IsLocal = false
	self.FirstPersonHidden = false
	self.GunOffsetHeld = false
	self.AimYaw = nil
	self.AimPitch = nil
	self.FlightProgress = nil
	self.Anchor = nil
	self.InkColor = COLORS.Neutral
	self.Culled = false
	self.WeaponHidden = false
	self.Relation = "None"
	self.AllyHidden = false
	self.HighlightAllowed = true
	self.AccentWanted = false
	self._outline = TeamOutline.palette(false)
	self._input = {
		Dt = 0,
		HasRoot = false,
		RootCFrame = CFrame.identity,
		FeetOffset = DISPLAY_FEET_OFFSET,
		StateId = CharacterState.Id.None,
		IsLocal = false,
		AimYaw = nil,
		AimPitch = nil,
		WallPoint = nil,
		WallNormal = nil,
	}
	self._kidPose = RigSolver.newPose(KidRig.BoneCount)
	self._squidPose = RigSolver.newPose(SquidRig.BoneCount)
	self._squidBones = {}
	self._squidParts = {}
	self._squidVisible = {}
	self._squidMeshScales = {}
	self._squidMeshBase = {}
	self._tankPose = RigSolver.newPose(#GearRig.Tank.Bones)
	self._tankBones = {}
	self._tankParts = {}
	self._tankMeshScales = {}
	self._tankMeshBase = {}
	self._weaponPose = RigSolver.newPose(#GearRig.Weapon.Bones)
	self._weaponBones = {}
	self._weaponParts = {}
	self._weaponMeshScales = {}
	self._weaponMeshBase = {}
	self._placeAll = {} -- gear parts are placed even while hidden (their attachments must follow)
	self.WeaponModelId = nil
	self.WeaponSkin = nil
	self._gun = nil
	self._gunParts = {}
	self._gunOffsets = {}
	self._gunMuzzle = nil
	self._gunCenter = Vector3.zero
	self._gunSupport = nil
	self._gunShown = false
	self._eyeHidden = false
	self.BackpackSkin = nil
	self._pack = nil
	self._packTemplate = nil
	self._packParts = {}
	self._packOffsets = {}
	self._packLiquid = nil
	self._packLiquidSize = Vector3.one
	self._packLiquidOffset = CFrame.identity
	self._packLiquidIndex = 0
	self._packFill = -1
	self._packShown = false
	self._packDepth = 0
	self._kidMode = "Hidden"
	self._kidDirty = true
	self._squidMode = "Hidden"
	self._detail = true
	self._moundShown = false
	self._moundLength = VIS.MoundBaseLength
	self._poseCountdown = 0
	self._poseDirty = true
	self._offscreen = false
	self._ghost = nil
	self._accent = nil
	self._accentTarget = nil
	self._accentFill = "None"
	self._accentStyle = "Ink"
	self._hitT = 0
	local params = RaycastParams.new()
	params.FilterType = Enum.RaycastFilterType.Exclude
	params.IgnoreWater = true
	self._raycastParams = params
	self._specialReady = false
	self._fill = 1
	self._tankInkIndex = self.Tank.PartIndex.TankInk
	self._time = 0
	setAllHidden(self.Squid, self._squidVisible)
	setAllHidden(self.Tank)
	setAllHidden(self.Weapon)
	return self :: Puppet
end

--[[
	Prepares a pooled puppet for a combatant: animator reset to the current state, everything hidden
	until the first Step. The avatar comes separately (SetTemplate).
]]
function Puppet.Assign(self: Puppet, combatantId: number, stateId: number)
	self.CombatantId = combatantId
	self.StateId = stateId
	self.Culled = false
	self.Animator:Reset(stateId)
	self._poseDirty = true
	self._kidDirty = true
	self._poseCountdown = combatantId % LOD.FarInterval -- stagger LOD updates across frames
	self._fill = -1
end

--[[
	Uses `template` (an avatar template, the Default template or a Mannequin) as the kid form.
	Idempotent; the previous clone goes back to the provider. Returns false when the template is not
	a usable R15 avatar (the kid form then shows nothing until another template is set).
]]
function Puppet.SetTemplate(self: Puppet, template: Model?): boolean
	if template == self.Template and (template == nil or self.Avatar ~= nil) then
		return true
	end
	local glass = self.Tank.Parts[self.Tank.PartIndex.TankGlass]
	local old = self.Avatar
	if old ~= nil then
		self._headTop.Parent = glass
		self._chest.Parent = glass
		self.Avatar = nil
		self._provider:Release(old)
	end
	self.Template = template
	self._kidDirty = true
	self._poseDirty = true
	if template == nil then
		return true
	end
	local avatar = self._provider:Acquire(template)
	if avatar == nil then
		return false
	end
	self.Avatar = avatar
	avatar:SetVisible(false)
	avatar.Model.Parent = self.Model
	self._headTop.CFrame = avatar.HeadTopOffset
	self._headTop.Parent = avatar:GetPart(avatar.Head)
	self._chest.CFrame = avatar.ChestOffset
	self._chest.Parent = avatar:GetPart(avatar.UpperTorso)
	self.Animator.RollPivotHeight = avatar.Skeleton.BodyHeight * AVATAR.RollPivot
	if self._accent and self._accentTarget ~= nil and self._accentTarget ~= self.Squid.Model then
		self._accentTarget = nil -- re-target on the next Step
	end
	return true
end

function Puppet.SetInkColor(self: Puppet, color: Color3)
	self.InkColor = color
	local dark = darken(color, COLORS.InkDarkFactor)
	local light = lighten(color, COLORS.InkLightMix)
	for _, built in { self.Squid, self.Tank, self.Weapon } do
		RigBuilder.setRoleColor(built, "Ink", color)
		RigBuilder.setRoleColor(built, "InkDark", dark)
		RigBuilder.setRoleColor(built, "InkLight", light)
	end
	self.Mound.Color = lighten(color, COLORS.MoundLightMix)
	local liquid = self._packLiquid
	if liquid ~= nil then
		liquid.Color = color -- wave H: the backpack's ink
	end
	local ghost = self._ghost
	if ghost then
		ghost.FillColor = color
		ghost.OutlineColor = light
	end
	if self._accent then
		self._accentStyle = "Dirty"
		self._accentFill = "Dirty"
	end
end

-- Team outline relation during a match (TeamOutline.Relation; styles: TeamOutline.style).
function Puppet.SetRelation(self: Puppet, relation: TeamOutline.Relation)
	if self.Relation == relation then
		return
	end
	self.Relation = relation
	if relation ~= "Enemy" then
		self._hitT = 0
	end
	if relation ~= "Ally" then
		self.AllyHidden = false -- a new teammate is not outlined before it is seen hidden
	end
end

-- (Chat 36) A teammate hidden from the camera gets its outline (TeamOutline/Tracker sets it).
function Puppet.SetAllyHidden(self: Puppet, hidden: boolean)
	self.AllyHidden = hidden
end

-- (Chat 36) The Highlight budget: false switches the Accent highlight off (TeamOutline/Budget).
function Puppet.SetHighlightAllowed(self: Puppet, allowed: boolean)
	self.HighlightAllowed = allowed
end

-- (Chat 36) Outline colours (TeamOutline.palette: normal or the colour-blind palette).
function Puppet.SetOutlinePalette(self: Puppet, palette: TeamOutline.Palette)
	if self._outline == palette then
		return
	end
	self._outline = palette
	if self._accent then
		self._accentStyle = "Dirty"
		self._accentFill = "Dirty"
	end
end

-- The local player hit this enemy: its outline fills solid red, held then faded (enemies only).
function Puppet.FlashHit(self: Puppet)
	if self.Relation == "Enemy" then
		self._hitT = OUTLINE.HitHold + OUTLINE.HitFade
	end
end

-- Special ready (INKWAVE: glow at a full gauge): the tank ink turns neon and the avatar glows.
function Puppet.SetSpecialReady(self: Puppet, ready: boolean)
	if self._specialReady == ready then
		return
	end
	self._specialReady = ready
	self.Tank.Parts[self._tankInkIndex].Material = if ready then Enum.Material.Neon else Enum.Material.SmoothPlastic
end

-- Shows/hides the placeholder weapon (other systems attach real weapon models at WeaponGrip).
function Puppet.SetWeaponHidden(self: Puppet, hidden: boolean)
	if self.WeaponHidden == hidden then
		return
	end
	self.WeaponHidden = hidden
	self._kidDirty = true
end

-- The model template of a weapon (ReplicatedStorage.WeaponModels.<id>); nil when it has none.
-- (2026-10-11) Where the free hand holds a gun model, in its Grip frame (CharacterVisualConfig.Kid.Support).
local function supportPoint(grip: BasePart, weaponId: string, muzzle: Attachment?): Vector3?
	local authored = grip:FindFirstChild("Support")
	if authored ~= nil and authored:IsA("Attachment") then
		return authored.Position
	end
	local listed = SUPPORT.Points[weaponId]
	if listed ~= nil then
		return listed
	end
	if muzzle == nil or -muzzle.Position.Z < SUPPORT.MinBarrel then
		return nil
	end
	local tip = muzzle.Position
	return Vector3.new(tip.X + SUPPORT.Side, tip.Y * SUPPORT.Height, tip.Z * SUPPORT.Reach)
end

local function weaponTemplate(weaponId: string?): Model?
	if weaponId == nil or weaponId == "" then
		return nil
	end
	local folder = ReplicatedStorage:FindFirstChild(WEAPON_MODELS_FOLDER)
	local template = if folder ~= nil then folder:FindFirstChild(weaponId) else nil
	if template ~= nil and template:IsA("Model") and template.PrimaryPart ~= nil then
		return template
	end
	return nil
end

--[[
	(2026-11-11, third-person polish) The kick strength (0..1) of gun `weaponId` for the puppet's animator, which needs
	it for shots that carry none (remote players, bots: "Fire" without data). ONE recoil model for both views: it is
	Shared.Weapons.Recoil's (the first-person polish build: Recoil.get(weaponId), Recoil.shot(profile, nil).Strength)
	when that module exists, looked up softly so this works before it lands; else CharacterVisualConfig.Polish.Recoil's
	Strengths / Default. nil: the part is off or there is no gun (the animator then plays the old kick).
]]
local recoilModel: any = nil
local recoilModelTried = false
local function recoilStrength(weaponId: string?): number?
	local config = RECOIL
	if config == nil or weaponId == nil then
		return nil
	end
	if not recoilModelTried then
		recoilModelTried = true
		local weapons = ReplicatedStorage.Shared:FindFirstChild("Weapons")
		local module = if weapons ~= nil then weapons:FindFirstChild("Recoil") else nil
		if module ~= nil and module:IsA("ModuleScript") then
			local ok, result = pcall(require :: any, module)
			recoilModel = if ok and type(result) == "table" then result else nil
		end
	end
	local model = recoilModel
	if model ~= nil and type(model.get) == "function" and type(model.shot) == "function" then
		local ok, strength = pcall(function(): any
			local profile = model.get(weaponId)
			local shot = if profile ~= nil then model.shot(profile, nil) else nil
			return if type(shot) == "table" then shot.Strength else nil
		end)
		if ok and type(strength) == "number" and strength == strength and strength > 0 then
			return strength
		end
	end
	local known = config.Strengths[weaponId]
	return if type(known) == "number" then known else config.Default
end

-- (2026-11-11, third-person polish) The share of a shot's muzzle rise the gun turns in the hand (the forearm takes the
-- rest: KidPoser), about its grip (the Grip frame: X right, Y up, -Z the barrel), with the sideways jump. nil = none.
local function gunKick(kid: KidPoser.Params): CFrame?
	local config = RECOIL
	local rise = kid.RecoilRise
	if config == nil or rise == nil or (rise == 0 and (kid.RecoilSide or 0) == 0) then
		return nil
	end
	return CFrame.Angles(rise * config.WristShare, kid.RecoilSide or 0, 0)
end
local function setGunShown(self: Puppet, shown: boolean)
	if self._gunShown == shown then
		return
	end
	self._gunShown = shown
	local modifier = if shown then 0 else 1
	for _, part in self._gunParts do
		part.LocalTransparencyModifier = modifier
	end
end

--[[
	Holds the model of `weaponId` (ReplicatedStorage.WeaponModels) in the right hand instead of the
	placeholder; nil, or an id without a model, brings the placeholder back. The model's Grip.Muzzle
	becomes the puppet's "Muzzle" attachment, so muzzle FX start at the barrel tip. Every part of the
	model is shown: the `Ivory` and `Dark` MeshParts are the two halves of ONE gun (one texture atlas),
	the invisible Grip only places it. Wave H: `skin` (default WeaponSlots.DefaultSkin: as authored) is
	drawn by Shared/Weapons/SkinLook (weapon showroom, 2026-10-08), so every client shows the Skin*
	attributes' looks; a skin's decor parts ride the grip like the halves.
]]
function Puppet.SetWeaponModel(self: Puppet, weaponId: string?, skin: string?)
	if weaponId == self.WeaponModelId and skin == self.WeaponSkin then
		return
	end
	self.WeaponModelId = weaponId
	self.WeaponSkin = skin
	-- (2026-11-11, third-person polish) the gun's kick strength, for shots that carry none (remote players, bots)
	local animator = self.Animator :: any
	if animator ~= nil and animator.SetRecoilStrength ~= nil then
		animator:SetRecoilStrength(recoilStrength(weaponId))
	end
	local old = self._gun
	if old ~= nil then
		self._gun = nil
		self._gunMuzzle = nil
		self._gunCenter = Vector3.zero
		self._gunSupport = nil
		table.clear(self._gunParts)
		table.clear(self._gunOffsets)
		old:Destroy()
	end
	local template = weaponTemplate(weaponId)
	if template == nil then
		self:SetWeaponHidden(false)
		return
	end
	local model = template:Clone()
	SkinLook.apply(model, skin) -- (weapon showroom) before the parts are collected: decor parts move with the gun
	local grip = model.PrimaryPart :: BasePart
	local gripCFrame = grip.CFrame
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
			item.LocalTransparencyModifier = 1
			table.insert(self._gunParts, item)
			table.insert(self._gunOffsets, gripCFrame:ToObjectSpace(item.CFrame))
		end
	end
	local muzzle = grip:FindFirstChild(RigContract.Attachments.Muzzle)
	self._gunMuzzle = if muzzle ~= nil and muzzle:IsA("Attachment") then muzzle else nil
	-- (2026-10-11) the box centre of the visible parts in the grip's frame (the first-person inspect turns about it)
	local minV, maxV = Vector3.one * math.huge, -Vector3.one * math.huge
	for index, item in self._gunParts do
		if item.Transparency < 1 then
			local offset = self._gunOffsets[index]
			local half = item.Size / 2
			for _, corner in BOX_CORNERS do
				local point = offset:PointToWorldSpace(half * corner)
				minV = minV:Min(point)
				maxV = maxV:Max(point)
			end
		end
	end
	self._gunCenter = if minV.X <= maxV.X then (minV + maxV) / 2 else Vector3.zero
	self._gunSupport = supportPoint(grip, weaponId :: string, self._gunMuzzle)
	self._gunShown = false
	model.Parent = self.Model
	self._gun = model
	self:SetWeaponHidden(true)
	self._kidDirty = true
	self._poseDirty = true
end

local function clearBackpack(self: Puppet)
	local old = self._pack
	self._pack = nil
	self._packTemplate = nil
	self.BackpackSkin = nil
	table.clear(self._packParts)
	table.clear(self._packOffsets)
	self._packLiquid = nil
	self._packLiquidIndex = 0
	self._packFill = -1
	self._packShown = false
	if old ~= nil then
		old:Destroy()
	end
end

local function setPackShown(self: Puppet, shown: boolean)
	if self._packShown == shown then
		return
	end
	self._packShown = shown
	local modifier = if shown then 0 else 1
	for _, part in self._packParts do
		part.LocalTransparencyModifier = modifier
	end
end

-- The liquid column for a tank fill 0..1: the part's height follows the fill, its bottom stays put.
local function applyPackFill(self: Puppet, fill: number)
	local liquid = self._packLiquid
	if liquid == nil then
		return
	end
	local full = self._packLiquidSize
	local level = math.clamp(fill, BACKPACK.LiquidMinFill, 1)
	liquid.Size = Vector3.new(full.X, full.Y * level, full.Z)
	self._packOffsets[self._packLiquidIndex] = self._packLiquidOffset * CFrame.new(0, -full.Y * (1 - level) * 0.5, 0)
end

--[[
	Wave H: wears a clone of the ink backpack `template` (ReplicatedStorage, CharacterVisualConfig.Backpack)
	scaled to Backpack.Height instead of the code-built tank, every part as authored (the Ivory and Dark
	canister halves, the glass and the liquid); `skin` is recorded for future skins. nil brings the tank
	back. Idempotent.
]]
function Puppet.SetBackpack(self: Puppet, template: Model?, skin: string?)
	local wantedSkin = skin or DEFAULT_SKIN
	if template == self._packTemplate and (template == nil or wantedSkin == self.BackpackSkin) then
		return
	end
	clearBackpack(self)
	self._kidDirty = true
	self._poseDirty = true
	if template == nil then
		return
	end
	local model = template:Clone()
	local boxCFrame, boxSize = model:GetBoundingBox()
	local scale = BACKPACK.Height / math.max(boxSize.Y, 1e-3)
	local yaw = CFrame.Angles(0, BACKPACK.Yaw, 0)
	for _, item in model:GetDescendants() do
		if item:IsA("BasePart") then
			item.Anchored = true
			item.CanCollide = false
			item.CanQuery = false
			item.CanTouch = false
			item.CastShadow = false
			item.LocalTransparencyModifier = 1
			local relative = boxCFrame:ToObjectSpace(item.CFrame)
			local offset = yaw * CFrame.new(relative.Position * scale) * relative.Rotation
			item.Size *= scale
			table.insert(self._packParts, item)
			table.insert(self._packOffsets, offset)
			if item.Name == BACKPACK.Liquid then
				self._packLiquid = item
				self._packLiquidIndex = #self._packParts
				self._packLiquidSize = item.Size
				self._packLiquidOffset = offset
				item.Material = BACKPACK.LiquidMaterial
				item.Color = self.InkColor
			end
		end
	end
	-- The pack hangs behind the UpperTorso: half its (scaled) depth behind the torso's back.
	self._packDepth = boxSize.Z * scale
	model.Name = "Backpack"
	model.Parent = self.Model
	self._pack = model
	self._packTemplate = template
	self.BackpackSkin = wantedSkin
end

-- Wave H (Chat 32, dev / specs): the held gun and the worn backpack as drawn (part name -> its
-- LocalTransparencyModifier), the liquid and how much of the code-built tank shows.
function Puppet.DescribeGear(self: Puppet): { [string]: any }
	local function parts(model: Instance?): { [string]: number }?
		if model == nil then
			return nil
		end
		local rows: { [string]: number } = {}
		for _, item in model:GetDescendants() do
			if item:IsA("BasePart") then
				rows[item.Name] = item.LocalTransparencyModifier
			end
		end
		return rows
	end
	local gun = self._gun
	local pack = self._pack
	local liquid = self._packLiquid
	local tankShown = 0
	for _, part in self.Tank.Parts do
		if part.LocalTransparencyModifier < 1 then
			tankShown += 1
		end
	end
	local packSize: Vector3? = nil
	if pack ~= nil then
		local _, size = pack:GetBoundingBox()
		packSize = size
	end
	return {
		Gun = if gun ~= nil then gun.Name else nil,
		GunParts = parts(gun),
		WeaponSkin = self.WeaponSkin,
		PlaceholderHidden = self.WeaponHidden,
		Backpack = pack ~= nil,
		BackpackSkin = self.BackpackSkin,
		BackpackParts = parts(pack),
		BackpackSize = packSize,
		LiquidColor = if liquid ~= nil then liquid.Color:ToHex() else nil,
		LiquidHeight = if liquid ~= nil then liquid.Size.Y else nil,
		InkColor = self.InkColor:ToHex(),
		TankPartsShown = tankShown,
	}
end

function Puppet.SetCharacter(self: Puppet, character: Model?, root: BasePart?)
	self.Character = character
	self.Root = root
	self._raycastParams.FilterDescendantsInstances = if character then { character } else {}
end

function Puppet.GetAttachment(self: Puppet, name: string): Attachment?
	if name == RigContract.Attachments.HeadTop then
		return self._headTop
	elseif name == RigContract.Attachments.Chest then
		return self._chest
	elseif name == RigContract.Attachments.Muzzle and self._gunMuzzle ~= nil then
		return self._gunMuzzle
	end
	return self.Weapon.Attachments[name] or self.Tank.Attachments[name] or self.Squid.Attachments[name]
end

--[[
	(2026-10-10, user request: the gun in first person) Writes the held gun model's parts placed at `grip` (its Grip
	CFrame) into parts / cframes from index 1 for one bulk move; returns the count (0 without a held model).
]]
function Puppet.PlaceViewGun(self: Puppet, grip: CFrame, parts: { BasePart }, cframes: { CFrame }): number
	local offsets = self._gunOffsets
	local count = 0
	for index, part in self._gunParts do
		count += 1
		parts[count] = part
		cframes[count] = grip * offsets[index]
	end
	return count
end

-- (2026-10-10) Grip -> Muzzle along the held model's barrel (studs); nil without a held model.
function Puppet.GetGunLength(self: Puppet): number?
	if self._gun == nil then
		return nil
	end
	local muzzle = self._gunMuzzle
	return if muzzle ~= nil then math.max(0.3, -muzzle.Position.Z) else 1.5
end

-- (2026-10-11) The held model's box centre in its Grip frame (zero without a held model): where the first-person
-- inspect turns the gun.
function Puppet.GetGunCenter(self: Puppet): Vector3
	return self._gunCenter
end

-- (2026-11-10, weapon inspect build) The free hand's point on the held gun, in its Grip frame (nil: no held model, or
-- a one-handed gun): the first-person arms rig's left hand goes back to it during the Showcase inspect.
function Puppet.GetGunSupport(self: Puppet): Vector3?
	return self._gunSupport
end

-- World position used for the death burst (the avatar's chest, or the squid body).
function Puppet.GetBurstPosition(self: Puppet): Vector3
	local anim = self.Animator
	if anim.Shown == "Squid" then
		return (anim.SquidBase * CFrame.new(0, SquidRig.CenterHeight, 0)).Position
	end
	local avatar = self.Avatar
	if avatar ~= nil then
		return avatar.World[avatar.UpperTorso].Position
	end
	return (anim.KidBase * CFrame.new(0, 2.8, 0)).Position
end

local function ensureGhost(self: Puppet): Highlight
	local ghost = self._ghost
	if ghost == nil then
		local created = Instance.new("Highlight")
		created.Name = "SwimGhost"
		created.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
		created.FillTransparency = VIS.GhostFillTransparency
		created.OutlineTransparency = VIS.GhostOutlineTransparency
		created.FillColor = self.InkColor
		created.OutlineColor = lighten(self.InkColor, COLORS.InkLightMix)
		created.Adornee = self.Squid.Model
		created.Enabled = false
		created.Parent = self.Model
		self._ghost = created
		return created
	end
	return ghost
end

local function ensureAccent(self: Puppet): Highlight
	local accent = self._accent
	if accent == nil then
		local created = Instance.new("Highlight")
		created.Name = "Accent"
		created.DepthMode = Enum.HighlightDepthMode.Occluded
		created.OutlineColor = self.InkColor
		created.OutlineTransparency = if AVATAR.Outline then AVATAR.OutlineTransparency else 1
		created.FillTransparency = 1
		created.Enabled = false
		created.Parent = self.Model
		self._accent = created
		self._accentTarget = nil
		self._accentFill = "None"
		self._accentStyle = "Ink"
		return created
	end
	return accent
end

--[[
	Team outline on whichever form is shown, the special-ready glow (pulsing ink fill) and the 6 Hz
	spawn-protection flash (white fill), all on the one Accent highlight. Properties are written only
	when they change (the glow pulse and hit fade write FillTransparency while they last).
	Styles (TeamOutline.style, Chat 36): Enemy = red, Occluded, a brief solid red fill when hit;
	Ally = green, AlwaysOnTop, outline only, and only while AllyHidden (also on a submerged
	teammate's mound); Off (a teammate in view, the local player) = no outline, fills only; Ink =
	the ink outline outside the gameplay phases. Nothing is drawn through walls but the hidden
	teammate's outline. HighlightAllowed = false (the budget) switches the Accent off; AccentWanted
	records whether it was wanted, for the next budget decision.
]]
local function updateAccent(self: Puppet, kidShown: boolean, squidShown: boolean, moundShown: boolean, ghost: boolean, flash: boolean, culled: boolean)
	local relation = self.Relation
	local style = TeamOutline.style(relation, self.AllyHidden)
	local target: Instance? = nil
	if kidShown and self.Avatar ~= nil then
		target = (self.Avatar :: AvatarKid).Model
	elseif squidShown then
		target = self.Squid.Model
	elseif moundShown and relation == "Ally" then
		target = self.Mound
	end
	-- fills never show through the map (a hidden teammate) nor on the swim mound
	local fills = style ~= "Ally" and target ~= self.Mound
	local glow = fills and self._specialReady
	local spawnFlash = fills and flash
	local hit = fills and relation == "Enemy" and self._hitT > 0
	local outlined = style == "Ally" or style == "Enemy" or (style == "Ink" and AVATAR.Outline)
	local wanted = target ~= nil and not ghost and not culled and (outlined or glow or spawnFlash or hit)
	self.AccentWanted = wanted
	local accent = self._accent
	if not wanted or not self.HighlightAllowed then
		if accent and accent.Enabled then
			accent.Enabled = false
		end
		return
	end
	local highlight = ensureAccent(self)
	if self._accentTarget ~= target then
		self._accentTarget = target
		highlight.Adornee = target
	end
	if not highlight.Enabled then
		highlight.Enabled = true
	end
	if style ~= self._accentStyle then
		self._accentStyle = style
		local palette = self._outline
		if style == "Ally" then
			highlight.DepthMode = Enum.HighlightDepthMode.AlwaysOnTop
			highlight.OutlineColor = palette.Ally
			highlight.OutlineTransparency = OUTLINE.OutlineTransparency
		elseif style == "Enemy" then
			highlight.DepthMode = Enum.HighlightDepthMode.Occluded
			highlight.OutlineColor = palette.Enemy
			highlight.OutlineTransparency = OUTLINE.OutlineTransparency
		elseif style == "Off" then
			highlight.DepthMode = Enum.HighlightDepthMode.Occluded
			highlight.OutlineTransparency = 1
		else
			highlight.DepthMode = Enum.HighlightDepthMode.Occluded
			highlight.OutlineColor = self.InkColor
			highlight.OutlineTransparency = if AVATAR.Outline then AVATAR.OutlineTransparency else 1
		end
	end
	local fill = if hit then "Hit" elseif spawnFlash then "Flash" elseif glow then "Glow" else "None"
	if fill ~= self._accentFill then
		self._accentFill = fill
		if fill == "Hit" then
			highlight.FillColor = self._outline.Hit
		elseif fill == "Flash" then
			highlight.FillColor = COLORS.FlashColor
			highlight.FillTransparency = SPAWN.FlashFillTransparency
		elseif fill == "Glow" then
			highlight.FillColor = lighten(self.InkColor, COLORS.InkLightMix)
		else
			highlight.FillTransparency = 1
		end
	end
	if fill == "Hit" then
		local strength = math.min(self._hitT / OUTLINE.HitFade, 1) -- 1 while held, then fades to 0
		highlight.FillTransparency = 1 - (1 - OUTLINE.HitFillTransparency) * strength
	elseif fill == "Glow" then
		local range = AVATAR.GlowTransparency
		local wave = 0.5 + 0.5 * math.sin(TAU * AVATAR.GlowHz * self._time)
		highlight.FillTransparency = range.Max + (range.Min - range.Max) * wave
	end
end

local function setKidVisible(self: Puppet, mode: FormMode, detail: boolean)
	local shown = mode ~= "Hidden"
	local avatar = self.Avatar
	if avatar ~= nil then
		avatar:SetVisible(shown)
	end
	-- Wave H: a worn backpack replaces the code-built tank.
	local packed = self._pack ~= nil
	applyFormMode(self.Tank, if shown and avatar ~= nil then "Shown" else "Hidden", detail, nil, packed)
	applyFormMode(self.Weapon, if shown and avatar ~= nil then "Shown" else "Hidden", detail, nil, self.WeaponHidden)
	setGunShown(self, shown and avatar ~= nil)
	setPackShown(self, shown and avatar ~= nil and packed)
end

-- Hides everything (pool release, culling); keeps the built instances.
function Puppet.HideAll(self: Puppet)
	if self._kidMode ~= "Hidden" or self._kidDirty then
		setKidVisible(self, "Hidden", self._detail)
		self._kidMode = "Hidden"
		self._kidDirty = false
	end
	if self._squidMode ~= "Hidden" then
		setAllHidden(self.Squid, self._squidVisible)
		self._squidMode = "Hidden"
	end
	if self._moundShown then
		self.Mound.LocalTransparencyModifier = 1
		self._moundShown = false
	end
	if self._ghost then
		self._ghost.Enabled = false
	end
	if self._accent then
		self._accent.Enabled = false
	end
end

-- Pool release: forget the binding and the avatar, hide. (Chat 48) `park`: where the hidden puppet waits for
-- its next bind (a Workspace folder: re-using it is then a move, not a Workspace entry); nil unparents it.
function Puppet.Release(self: Puppet, park: Instance?)
	self:HideAll()
	self:SetTemplate(nil)
	self:SetSpecialReady(false)
	self:SetRelation("None")
	self.AllyHidden = false
	self.HighlightAllowed = true
	self.AccentWanted = false
	self.WeaponHidden = self._gun ~= nil -- the held model stays (SetWeaponModel swaps it on the next bind)
	self.Animator:SetEmote("None")
	self.CombatantId = 0
	self.Root = nil
	self.Character = nil
	self.Anchor = nil
	self.AimYaw = nil
	self.AimPitch = nil
	self.FlightProgress = nil
	self.IsLocal = false
	self.FirstPersonHidden = false
	self.GunOffsetHeld = false
	self._raycastParams.FilterDescendantsInstances = {}
	self.Model.Name = RigContract.ModelNames.Puppet -- a parked puppet keeps no combatant's name
	self.Model.Parent = park
end

local function probeWall(self: Puppet, rootCFrame: CFrame): (Vector3?, Vector3?)
	local look = rootCFrame.LookVector
	local flat = Vector3.new(look.X, 0, look.Z)
	if flat.Magnitude < 1e-3 then
		return nil, nil
	end
	local origin = rootCFrame.Position
	local result = Workspace:Raycast(origin, flat.Unit * SQUID.WallProbeDistance, self._raycastParams)
	if result and math.abs(result.Normal.Y) < 0.6 then
		return result.Position, result.Normal
	end
	return nil, nil
end

-- Places the avatar and its gear for the current kid pose (KidPoser output in self._kidPose).
local function placeKid(self: Puppet, avatar: AvatarKid, ctx: FrameContext, count: number): number
	local anim = self.Animator
	local presence = math.min(anim.KidPresence, 1)
	local grounded = anim.Kid.Grounded
	local sink = (1 - presence) * avatar.Skeleton.BodyHeight * AVATAR.SinkDepth * grounded
	avatar:Solve(self._kidPose, anim.KidBase * CFrame.new(0, avatar.Skeleton.FeetOffset - sink, 0))
	-- (2026-10-11, walk anim polish; reference/walk_anim) the two-handed hold, whatever the avatar's proportions:
	-- on the move the gun sits in the low-ready carry, across the body at the avatar's carry anchor, the right hand
	-- reached onto its grip (KidPoser.carryWeight); the left hand reaches onto its handguard as much as the pose holds
	-- it there (KidPoser.supportWeight: the carry, or aiming). Never while the controller turns the gun on top of the
	-- hand (GunOffsetHeld); the inspect lets go by itself (InspectWeight).
	if self._gun ~= nil and not self.GunOffsetHeld then
		local kid = anim.Kid
		local solved = avatar.World
		local torso = solved[avatar.UpperTorso]
		local right = avatar.RightArm
		local carry = KidPoser.carryWeight(kid)
		if right ~= nil and carry > 0.001 then
			if right.Rigid then
				-- (2026-11-08, R6; reference/avatar_r6) a one-piece arm points at the carry anchor; the gun takes the anchor's angle
				local anchor = torso * avatar.CarryAnchor
				AvatarRig.reachArm(right, solved, anchor.Position, torso:VectorToWorldSpace(CARRY_POLE), carry)
				local held = solved[avatar.RightHand] * avatar.GripOffset
				avatar.GripOverride = CFrame.new(held.Position) * held.Rotation:Lerp(anchor.Rotation, carry)
			else
				local hand = (torso * avatar.CarryAnchor) * avatar.GripOffset:Inverse()
				AvatarRig.reachArm(right, solved, hand.Position, torso:VectorToWorldSpace(CARRY_POLE), carry)
				local reached = solved[avatar.RightHand]
				solved[avatar.RightHand] = CFrame.new(reached.Position) * reached.Rotation:Lerp(hand.Rotation, carry)
			end
		end
		-- (2026-11-10, weapon inspect build; reference/weapon_inspect) the Showcase inspect, as everyone else sees it: the
		-- gun comes up level in front of the chest, its barrel ahead, the right hand on its grip (Kid.InspectShow = the
		-- hold's weight; the turn itself rides on top in the hand: CharacterVisualController's applyInspectGun). It takes
		-- over from whatever the carry left this frame, so nothing pops where the two cross.
		local showing = kid.InspectShow
		if right ~= nil and showing > 0.001 then
			local halfDepth = avatar.Skeleton.Parts[avatar.UpperTorso].Size.Z * 0.5
			local anchor = torso
				* CFrame.new(SHOW_CHEST.Side, SHOW_CHEST.Height, -(halfDepth + SHOW_CHEST.Front))
				* InspectShow.barrel(self.WeaponModelId):Inverse()
			if right.Rigid then
				AvatarRig.reachArm(right, solved, anchor.Position, torso:VectorToWorldSpace(CARRY_POLE), showing)
				local held = solved[avatar.RightHand] * avatar.GripOffset
				local from = avatar.GripOverride or held
				avatar.GripOverride = CFrame.new(held.Position) * from.Rotation:Lerp(anchor.Rotation, showing)
			else
				local hand = anchor * avatar.GripOffset:Inverse()
				-- an avatar with short arms holds the gun as far out as it reaches: past its reach the arm would let go
				-- (AvatarRig.reachArm fades out there) and the gun would stay down
				local target = hand.Position
				local shoulder = solved[right.Upper]:PointToWorldSpace(right.Shoulder)
				local elbow = solved[right.Lower]:PointToWorldSpace(right.Elbow)
				local reach = ((elbow - shoulder).Magnitude + (solved[right.Hand].Position - elbow).Magnitude) * SHOW_REACH
				local out = target - shoulder
				if out.Magnitude > reach and reach > 0 then
					target = shoulder + out.Unit * reach
				end
				AvatarRig.reachArm(right, solved, target, torso:VectorToWorldSpace(CARRY_POLE), showing)
				local reached = solved[avatar.RightHand]
				solved[avatar.RightHand] = CFrame.new(reached.Position) * reached.Rotation:Lerp(hand.Rotation, showing)
			end
		end
		local arm, support = avatar.LeftArm, self._gunSupport
		local weight = if arm ~= nil and support ~= nil then KidPoser.supportWeight(kid) else 0
		-- (2026-11-10) during the Showcase inspect the free hand is on the gun as much as the motion keeps it there
		-- (Kid.InspectLeft), reaching for its point on the TURNED gun
		local shown = if arm ~= nil and support ~= nil then showing * kid.InspectLeft else 0
		if math.max(weight, shown) > 0.001 then
			local grip = avatar.GripOverride or solved[avatar.RightHand] * avatar.GripOffset
			local kicked = gunKick(kid) -- (2026-11-11, third-person polish) the free hand stays on the kicked gun
			if kicked ~= nil then
				grip *= kicked
			end
			if shown > 0.001 then
				grip *= kid.InspectGun
			end
			local pole = torso:VectorToWorldSpace(SUPPORT.Pole)
			AvatarRig.reachArm(arm :: AvatarRig.ArmChain, solved, grip:PointToWorldSpace(support :: Vector3), pole, math.max(weight, shown))
		end
	end
	count = avatar:Append(ctx.Parts, ctx.CFrames, count)

	-- Ink tank on the UpperTorso back (bounce + ink column), weapon in the right hand.
	-- (Chat 37) The code-built tank and placeholder weapon are hidden while a backpack / a held gun model replace
	-- them (wave H: always): their parts are no longer moved every pose (~10 of ~23 bulk-moved parts per avatar;
	-- the tank's Back and the placeholder's WeaponGrip attachments have no consumers, and Muzzle is the gun's).
	local kid = anim.Kid
	local world = avatar.World
	if self._pack == nil then
		local tankPose = self._tankPose
		tankPose.TY[1] = kid.TankBounce
		tankPose.P[1] = kid.TankBounce * 0.4
		tankPose.TY[2] = -(1 - math.clamp(kid.InkFill, 0, 1)) * GearRig.TankInkHeight * 0.5
		RigSolver.solve(self.Tank, tankPose, self._tankBones, self._tankParts)
		count = RigSolver.place(
			self.Tank,
			self._tankParts,
			world[avatar.UpperTorso] * avatar.TankOffset,
			1,
			1,
			1,
			self._placeAll,
			self._tankMeshScales,
			self._tankMeshBase,
			ctx.Parts,
			ctx.CFrames,
			count
		)
	end
	local grip = avatar.GripOverride or world[avatar.RightHand] * avatar.GripOffset
	-- (2026-11-11, third-person polish) a shot turns the gun in the hand (the muzzle rises about the grip)
	local gripKick = gunKick(kid)
	if gripKick ~= nil then
		grip *= gripKick
	end
	if not self.WeaponHidden or self._gunMuzzle == nil then
		RigSolver.solve(self.Weapon, self._weaponPose, self._weaponBones, self._weaponParts)
		count = RigSolver.place(
			self.Weapon,
			self._weaponParts,
			grip,
			1,
			1,
			1,
			self._placeAll,
			self._weaponMeshScales,
			self._weaponMeshBase,
			ctx.Parts,
			ctx.CFrames,
			count
		)
	end
	-- The held weapon model (SetWeaponModel) rides the same grip; (2026-10-10) in first person the controller places
	-- it in front of the camera instead (PlaceViewGun).
	if not self._eyeHidden then
		local offsets = self._gunOffsets
		for index, part in self._gunParts do
			count += 1
			ctx.Parts[count] = part
			ctx.CFrames[count] = grip * offsets[index]
		end
	end
	-- Wave H: the worn backpack hangs behind the UpperTorso (the tank's place, its back against the torso).
	if self._pack ~= nil then
		local torsoHalfDepth = avatar.TankOffset.Position.Z - GearRig.TankRadius - GearRig.TankGap
		local back = world[avatar.UpperTorso]
			* CFrame.new(0, BACKPACK.Lift, torsoHalfDepth + BACKPACK.Gap + self._packDepth * 0.5)
		local packOffsets = self._packOffsets
		for index, part in self._packParts do
			count += 1
			ctx.Parts[count] = part
			ctx.CFrames[count] = back * packOffsets[index]
		end
	end
	return count
end

--[[
	Advances the animation by dt and appends this puppet's parts to the bulk-move lists.
	Returns the one-frame animator events (the controller turns them into signals).
]]
function Puppet.Step(self: Puppet, dt: number, ctx: FrameContext): { PuppetAnimator.Event }
	local profile = Puppet.Profile
	if profile ~= nil then
		-- (Chat 37) Studio diagnostics: where a puppet's frame goes (animator / accents / pose)
		local started = os.clock()
		local events = Puppet._step(self, dt, ctx, profile)
		profile.Total = (profile.Total or 0) + (os.clock() - started)
		profile.Calls = (profile.Calls or 0) + 1
		return events
	end
	return Puppet._step(self, dt, ctx, nil)
end

-- (Chat 37) Optional profile: seconds per part of Puppet.Step, accumulated while this is a table.
Puppet.Profile = nil :: { [string]: number }?

-- (audit 2026-11-13, Round 5, client_gameplay#46) How far a pose countdown moves this frame: one frame, or (switch
-- CountSeconds on this module, an interval above 1) the frame's time in 60ths of a second. Pure: specs pass the switch.
local function poseTick(interval: number, dt: number, seconds: boolean): number
	return if seconds and interval > 1 then dt * 60 else 1
end
Puppet._poseTick = poseTick -- (specs)

function Puppet._step(self: Puppet, dt: number, ctx: FrameContext, profile: { [string]: number }?): { PuppetAnimator.Event }
	local anim = self.Animator
	local input = self._input
	self._time += dt
	input.Dt = dt
	input.StateId = self.StateId
	input.IsLocal = self.IsLocal
	input.AimYaw = self.AimYaw
	input.AimPitch = self.AimPitch
	input.FlightProgress = self.FlightProgress
	input.WallPoint, input.WallNormal = nil, nil
	local root = self.Root
	local anchor = self.Anchor
	if anchor ~= nil then
		input.HasRoot = true
		input.RootCFrame = anchor * CFrame.new(0, DISPLAY_FEET_OFFSET, 0)
		input.FeetOffset = DISPLAY_FEET_OFFSET
	elseif root ~= nil and root.Parent ~= nil then
		input.HasRoot = true
		local rootCFrame = root.CFrame
		input.RootCFrame = rootCFrame
		input.FeetOffset = Puppet.feetOffsetOf(root)
		if self.StateId == WALL_STATE then
			input.WallPoint, input.WallNormal = probeWall(self, rootCFrame)
		end
	else
		input.HasRoot = false
	end

	local animStart = if profile ~= nil then os.clock() else 0
	anim:Step(input)
	local animEnd = if profile ~= nil then os.clock() else 0
	if profile ~= nil then
		profile.Animator = (profile.Animator or 0) + (animEnd - animStart)
	end

	-- Level of detail from the camera distance.
	local offset = anim.Feet - ctx.CameraPosition
	local realDistance = offset.Magnitude
	local distance = realDistance / math.max(ctx.QualityScale, 0.05)
	local culled = anim.Hidden or not input.HasRoot or distance > LOD.CullDistance
	self.Culled = culled
	local detail = distance < LOD.MidDistance
	local midInterval = if ctx.Crowded then LOD.CrowdMidInterval else LOD.MidInterval
	local interval = if distance < LOD.NearDistance then 1 elseif distance < LOD.FarDistance then midInterval else LOD.FarInterval
	-- (Chat 37) Outside the camera's view cone nobody sees the pose: it is refreshed rarely (bulk-moving every
	-- part of 15 avatars was the client's biggest cost) and at once when the puppet comes back into view.
	local look = ctx.CameraLook
	local cosLimit = ctx.CosLimit
	if look ~= nil and cosLimit ~= nil and realDistance > LOD.OffscreenNear then
		local centre = offset + Vector3.new(0, LOD.OffscreenHeight, 0)
		local length = centre.Magnitude
		local offscreen = centre:Dot(look) / length + math.min(1, LOD.OffscreenRadius / length) < cosLimit
		if offscreen then
			interval = math.max(interval, LOD.OffscreenInterval)
		elseif self._offscreen then
			self._poseDirty = true
		end
		self._offscreen = offscreen
	elseif self._offscreen then
		self._offscreen = false
		self._poseDirty = true
	end

	-- An airborne avatar cannot sink into the ground: it simply disappears below half presence.
	local avatar = self.Avatar
	local kidShown = anim.KidVisible
		and avatar ~= nil
		and (anim.Kid.Grounded > 0.5 or anim.KidPresence >= AVATAR.AirHidePresence)
	-- (2026-10-10) first person (FirstPersonHidden): hidden, but posed and placed below like a shown kid
	local eyeHidden = self.FirstPersonHidden and kidShown and not culled
	self._eyeHidden = eyeHidden
	local kidMode: FormMode = if culled or not kidShown or eyeHidden then "Hidden" else "Shown"
	-- (2026-11-03, squid first person: "when a player is in Squid mode, it stays in 1st person") the local squid is hidden
	-- from its own first-person camera like the kid (the camera sits at its eyes)
	local squidMode: FormMode = if culled or not anim.SquidVisible or self.FirstPersonHidden
		then "Hidden"
		elseif anim.SquidGhost then "Ghost"
		elseif anim.SquidEyesHidden then "NoEyes"
		else "Shown"
	if self._kidDirty or kidMode ~= self._kidMode or (kidMode ~= "Hidden" and detail ~= self._detail) then
		setKidVisible(self, kidMode, detail)
		self._kidMode = kidMode
		self._kidDirty = false
		self._poseDirty = true
	end
	if squidMode ~= self._squidMode or (squidMode ~= "Hidden" and detail ~= self._detail) then
		applyFormMode(self.Squid, squidMode, detail, self._squidVisible)
		self._squidMode = squidMode
		self._poseDirty = true
	end
	self._detail = detail
	-- (2026-10-10, user request) first person: the held gun stays visible, in front of the camera (PlaceViewGun)
	if eyeHidden and self._gun ~= nil then
		setGunShown(self, true)
	elseif kidMode == "Hidden" then
		-- (2026-11-03, FPS template port: "make sure a user can still go in ink mode") first person straight into a hidden
		-- kid (squid form, a splat) left kidMode "Hidden" unchanged, so setKidVisible never ran and the gun forced shown
		-- above floated where the first-person view last put it; hide it with the kid (setGunShown skips no-ops)
		setGunShown(self, false)
	end

	-- Team outline: the hit fill counts down.
	if self._hitT > 0 then
		self._hitT = math.max(self._hitT - dt, 0)
	end

	-- Local swim ghost (seen through the floor/wall); team outline, special glow, spawn flash.
	local ghostOn = squidMode == "Ghost"
	if ghostOn then
		ensureGhost(self).Enabled = true
	elseif self._ghost then
		self._ghost.Enabled = false
	end
	updateAccent(
		self,
		kidMode ~= "Hidden",
		squidMode == "Shown" or squidMode == "NoEyes",
		anim.MoundVisible and not culled and not self.FirstPersonHidden, -- (2026-11-03) not under its own FP camera
		ghostOn,
		anim.Flash,
		culled
	)

	-- Ink column follows the smoothed tank fill.
	local fill = anim.Kid.InkFill
	if math.abs(fill - self._fill) > 0.004 then
		self._fill = fill
		self._tankMeshBase[self._tankInkIndex] = Vector3.new(math.max(fill, 0.001), 1, 1)
	end
	-- Wave H: so does the backpack's liquid (resized only while it is shown and the fill moved).
	if self._packShown and math.abs(fill - self._packFill) > 0.01 then
		self._packFill = fill
		applyPackFill(self, fill)
		self._poseDirty = true
	end

	-- Pose and placement at the LOD rate (every frame near the camera, every 2nd / 4th frame further
	-- away, staggered per puppet). Skipped frames move nothing: the parts keep their last CFrames.
	local poseStart = if profile ~= nil then os.clock() else 0
	if profile ~= nil then
		profile.Visibility = (profile.Visibility or 0) + (poseStart - animEnd)
	end
	-- (audit 2026-11-13, Round 5, client_gameplay#46) switch CountSeconds on this module (unset = off = frames, today's):
	-- the countdown runs in 60ths of a second, so a mid / far / off-screen puppet poses as often at 30 fps as at 144 (a
	-- near one, interval 1, still poses every frame)
	self._poseCountdown -= poseTick(interval, dt, script:GetAttribute("CountSeconds") == true)
	local update = self._poseDirty or self._poseCountdown <= 0
	if not update then
		return anim.Events
	end
	if profile ~= nil then
		profile.Poses = (profile.Poses or 0) + 1
	end
	if self._poseCountdown <= 0 then
		self._poseCountdown = interval -- forced (dirty) updates keep the staggered phase
	end
	self._poseDirty = false

	local count = ctx.Count
	if (kidMode ~= "Hidden" or eyeHidden) and avatar ~= nil then
		-- (2026-11-12, third-person polish) a one-piece torso (R6): KidPoser keeps its legs from tipping with the chest
		anim.Kid.Rigid = avatar.Skeleton.Rig == "R6"
		KidPoser.solve(anim.Kid, self._kidPose)
		count = placeKid(self, avatar, ctx, count)
	elseif avatar ~= nil and not culled then
		-- Hidden kid of a living combatant (squid form): its Head and UpperTorso keep following the
		-- root in their rest pose, so the HeadTop / Chest attachments (name tags, FX) stay with it.
		local base = anim.KidBase * CFrame.new(0, avatar.Skeleton.FeetOffset, 0)
		local rest, world = avatar.Skeleton.Rest, avatar.World
		local head, torso = avatar.Head, avatar.UpperTorso
		world[head] = base * rest[head]
		world[torso] = base * rest[torso]
		ctx.Parts[count + 1] = avatar:GetPart(head)
		ctx.CFrames[count + 1] = world[head]
		ctx.Parts[count + 2] = avatar:GetPart(torso)
		ctx.CFrames[count + 2] = world[torso]
		count += 2
	end
	if squidMode ~= "Hidden" then
		SquidPoser.solve(anim.Squid, self._squidPose)
		RigSolver.solve(self.Squid, self._squidPose, self._squidBones, self._squidParts)
		local s = anim.SquidScale
		count = RigSolver.place(
			self.Squid,
			self._squidParts,
			anim.SquidBase,
			s.X,
			s.Y,
			s.Z,
			self._squidVisible,
			self._squidMeshScales,
			self._squidMeshBase,
			ctx.Parts,
			ctx.CFrames,
			count
		)
	end

	local moundShown = anim.MoundVisible and not culled
	if moundShown ~= self._moundShown then
		self._moundShown = moundShown
		self.Mound.LocalTransparencyModifier = if moundShown then 0 else 1
	end
	if moundShown then
		if math.abs(anim.MoundLength - self._moundLength) > 0.02 then
			self._moundLength = anim.MoundLength
			self.MoundMesh.Scale = Vector3.new(1, 1, anim.MoundLength / VIS.MoundBaseLength)
		end
		count += 1
		ctx.Parts[count] = self.Mound
		ctx.CFrames[count] = anim.MoundCFrame
	end
	ctx.Count = count
	if profile ~= nil then
		profile.Pose = (profile.Pose or 0) + (os.clock() - poseStart)
	end
	return anim.Events
end

function Puppet.Destroy(self: Puppet)
	self:SetTemplate(nil)
	self.Model:Destroy()
end

-- Exposed for display puppets and tests.
Puppet.DisplayFeetOffset = DISPLAY_FEET_OFFSET

return Puppet
