--!strict
--[[
	CharacterRig — the physical gameplay character (ARCHITECTURE.md §9, decision D3).

	  * The HumanoidRootPart is a Ball of diameter 2 * Body.Radius whose bottom sits Body.KidBodyLift
	    above the feet (root centre = feet + KidBodyLift + Radius = GetFeetOffset(), the same in both
	    forms). Steps up to the step height pass under it and the ground probe snaps the feet onto
	    them; the round bottom fits every walkable slope and slides off ledge edges. Zero friction and
	    elasticity.
	  * Form colliders (Chat 06B, INKWAVE §4.1 "collider height changes in the same frame"): massless
	    pieces welded to the root, children of it (ColliderNames). Kid form = the root ball + a waist
	    cylinder + a top ball: INKWAVE's capsule from KidBodyLift to KidHeight (5.8), so kids are
	    blocked by gaps lower than 5.8. Squid form = one ball from SquidBodyLift (0.64) to SquidHeight
	    (2.2): INKWAVE's squid capsule, whose radius is clamped to half its height (0.78). Only the
	    current form's pieces collide (SetColliderForm, called by whoever simulates the character, in
	    the same step as the form change); the root keeps its size and offset, so every
	    GetFeetOffset() user is unaffected. Squid -> kid needs room: see FormFit.
	  * Grates (Keys.CollisionGroups.Grate): the kid pieces (Body group) collide with them, the squid
	    piece (Squid group) passes through; probes follow the same groups (GroupFor).
	  * Every other part is visual: non-colliding, non-queryable, massless, in the Visual collision
	    group (which collides with nothing), so the Humanoid can never re-enable collisions.
	  * Characters never collide with each other (Body/Squid vs Body/Squid off); INKWAVE only
	    soft-pushes actors.
	  * The Humanoid, if present, never drives locomotion: EvaluateStateMachine = false (no forces,
	    no sensors, no collision changes, no automatic states), AutoRotate off. The gameplay character
	    is hidden (the visible avatar is a client puppet, Chat 18/18B), so Roblox's default `Animate`
	    script is removed from it (no animation work, no replicated animation tracks).
	  * Whoever simulates the character (the owning client, or the server for bots) attaches the
	    driver constraints: an anti-gravity VectorForce (MovementCore's gravity is the only one) and a
	    rigid AlignOrientation holding the body yaw.

	Server calls: EnsureCollisionGroups (once), ConfigureCharacter (every spawn, before parenting).
	Owner: Chat 03 (form colliders, grates: Chat 06B).
]]

local PhysicsService = game:GetService("PhysicsService")
local ReplicatedStorage = game:GetService("ReplicatedStorage")
local Workspace = game:GetService("Workspace")

local PlayerConfig = require(ReplicatedStorage.Shared.Config.PlayerConfig)
local Keys = require(ReplicatedStorage.Shared.Types.Keys)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)

local BODY = PlayerConfig.Body

export type Form = RigContract.Form -- (audit 2026-11-12, shared#46) one owner: Characters/RigContract

export type DriverParts = {
	Attachment: Attachment,
	AntiGravity: VectorForce,
	Align: AlignOrientation,
	Hold: LinearVelocity, -- Chat 06B: holds the vertical velocity while grounded (see AttachDriver)
}

-- The collider pieces welded to the root (Chat 06B).
export type FormColliders = {
	KidWaist: BasePart?, -- nil when the kid capsule is no taller than the root ball
	KidTop: BasePart,
	Squid: BasePart,
}

-- One form's collider, relative to the feet: bottom and top heights and the (horizontal) radius.
export type FormExtents = { Bottom: number, Top: number, Radius: number }

local CharacterRig = {}

-- Collision group names come from Types/Keys.CollisionGroups (single source of truth).
CharacterRig.CollisionGroups = table.freeze({
	Body = Keys.CollisionGroups.CharacterBody, -- the root and the kid pieces
	Visual = Keys.CollisionGroups.CharacterVisual,
	Squid = Keys.CollisionGroups.CharacterSquid, -- the squid piece: collides with the world, not grates
	Grate = Keys.CollisionGroups.Grate, -- grates and rails (map parts, set at runtime by Grates)
	GratePass = Keys.CollisionGroups.GratePass, -- query-only: rays that pass grates (camera)
})

CharacterRig.RootName = "HumanoidRootPart"

-- Children of the root (Chat 06B). Never visual parts.
CharacterRig.ColliderNames = table.freeze({
	KidWaist = "InkwaveKidWaist",
	KidTop = "InkwaveKidTop",
	Squid = "InkwaveSquidBody",
})
local COLLIDER_WELD = "InkwaveColliderWeld"
local IS_COLLIDER_NAME: { [string]: boolean } = {
	[CharacterRig.ColliderNames.KidWaist] = true,
	[CharacterRig.ColliderNames.KidTop] = true,
	[CharacterRig.ColliderNames.Squid] = true,
}

-- Roblox's default character animation script (players' characters get it from the engine).
CharacterRig.DefaultAnimateName = "Animate"

-- Form collider geometry, derived from Body (studs above the feet).
local ROOT_CENTRE = BODY.KidBodyLift + BODY.Radius
local KID_TOP_CENTRE = math.max(ROOT_CENTRE, BODY.KidHeight - BODY.Radius)
local SQUID_RADIUS = math.min(BODY.Radius, (BODY.SquidHeight - BODY.SquidBodyLift) / 2)
local SQUID_CENTRE = BODY.SquidBodyLift + SQUID_RADIUS
local KID_EXTENTS: FormExtents =
	table.freeze({ Bottom = BODY.KidBodyLift, Top = KID_TOP_CENTRE + BODY.Radius, Radius = BODY.Radius })
local SQUID_EXTENTS: FormExtents =
	table.freeze({ Bottom = BODY.SquidBodyLift, Top = SQUID_CENTRE + SQUID_RADIUS, Radius = SQUID_RADIUS })

-- Names of the driver instances created on the root by the simulating side (never replicated).
CharacterRig.DriverNames = table.freeze({
	Attachment = "InkwaveDriverAttachment",
	AntiGravity = "InkwaveAntiGravity",
	Align = "InkwaveFacing",
	Hold = "InkwaveGroundHold",
})

-- Distance from the feet to the root part centre (the same in both forms).
function CharacterRig.GetFeetOffset(): number
	return ROOT_CENTRE
end

-- Size of the root ball (the kid collider's bottom; GetFeetOffset is its centre).
function CharacterRig.GetColliderSize(): Vector3
	return Vector3.one * (2 * BODY.Radius)
end

-- The form's collider relative to the feet (Kid: 1.4 .. 5.8, radius 1.52; Squid: 0.64 .. 2.2, radius 0.78).
function CharacterRig.GetFormExtents(form: Form): FormExtents
	return if form == "Squid" then SQUID_EXTENTS else KID_EXTENTS
end

-- The collision group whose collidability a form's body and probes use (squids pass grates).
function CharacterRig.GroupFor(form: Form): string
	return if form == "Squid" then CharacterRig.CollisionGroups.Squid else CharacterRig.CollisionGroups.Body
end

--[[
	Registers the character, grate and query collision groups and their pairs (server; idempotent).
	Body (kid colliders) collides with the world and grates; Squid collides with the world only;
	characters never collide with each other; Visual collides with nothing; GratePass (queries)
	sees everything but grates.
]]
function CharacterRig.EnsureCollisionGroups()
	local groups = CharacterRig.CollisionGroups
	for _, name in { groups.Body, groups.Visual, groups.Squid, groups.Grate, groups.GratePass } do
		if not PhysicsService:IsCollisionGroupRegistered(name) then
			PhysicsService:RegisterCollisionGroup(name)
		end
	end
	PhysicsService:CollisionGroupSetCollidable(groups.Body, groups.Body, false)
	PhysicsService:CollisionGroupSetCollidable(groups.Squid, groups.Squid, false)
	PhysicsService:CollisionGroupSetCollidable(groups.Squid, groups.Body, false)
	PhysicsService:CollisionGroupSetCollidable(groups.Squid, groups.Grate, false)
	PhysicsService:CollisionGroupSetCollidable(groups.GratePass, groups.Grate, false)
	for _, other in { groups.Visual, groups.Body, groups.Squid, groups.Grate, groups.GratePass, "Default" } do
		PhysicsService:CollisionGroupSetCollidable(groups.Visual, other, false)
	end
end

-- Registration never goes away in a session, so a positive answer is cached.
local registeredGroups: { [string]: boolean } = {}
local function groupRegistered(name: string): boolean
	if registeredGroups[name] then
		return true
	end
	local ok, registered = pcall(PhysicsService.IsCollisionGroupRegistered, PhysicsService, name)
	if ok and registered == true then
		registeredGroups[name] = true
		return true
	end
	return false
end

-- True when `name` is a registered collision group (clients see the server's groups).
function CharacterRig.IsGroupRegistered(name: string): boolean
	return groupRegistered(name)
end

function CharacterRig.ConfigureRoot(root: BasePart)
	if root:IsA("Part") then
		root.Shape = Enum.PartType.Ball
	end
	root.Size = CharacterRig.GetColliderSize()
	root.CanCollide = true
	root.Massless = false
	root.CustomPhysicalProperties =
		PhysicalProperties.new(BODY.ColliderDensity, BODY.ColliderFriction, BODY.ColliderElasticity, 100, 100)
	if groupRegistered(CharacterRig.CollisionGroups.Body) then
		root.CollisionGroup = CharacterRig.CollisionGroups.Body
	end
end

function CharacterRig.ConfigureVisualPart(part: BasePart)
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.Massless = true
	if groupRegistered(CharacterRig.CollisionGroups.Visual) then
		part.CollisionGroup = CharacterRig.CollisionGroups.Visual
	end
end

function CharacterRig.NeutraliseHumanoid(humanoid: Humanoid)
	humanoid.EvaluateStateMachine = false
	humanoid.AutoRotate = false
end

function CharacterRig.FindRoot(model: Model): BasePart?
	local root = model:FindFirstChild(CharacterRig.RootName)
	if root ~= nil and root:IsA("BasePart") then
		return root
	end
	return nil
end

-- True for the form collider pieces (children of the root with a ColliderNames name).
function CharacterRig.IsColliderPart(instance: Instance): boolean
	local parent = instance.Parent
	return IS_COLLIDER_NAME[instance.Name] == true
		and instance:IsA("BasePart")
		and parent ~= nil
		and parent.Name == CharacterRig.RootName
end

-- The collider pieces' offsets from the root centre (the cylinder's axis is its local X).
local function waistLength(): number
	return KID_TOP_CENTRE - ROOT_CENTRE
end

local function configurePiece(root: BasePart, piece: Part, group: string, offset: CFrame)
	piece.Anchored = false
	piece.Massless = true
	piece.CanTouch = false
	piece.CastShadow = false
	piece.Transparency = 1
	piece.CustomPhysicalProperties =
		PhysicalProperties.new(BODY.ColliderDensity, BODY.ColliderFriction, BODY.ColliderElasticity, 100, 100)
	if groupRegistered(group) then
		piece.CollisionGroup = group
	end
	local weld = piece:FindFirstChild(COLLIDER_WELD)
	if weld == nil or not weld:IsA("Weld") then
		local created = Instance.new("Weld")
		created.Name = COLLIDER_WELD
		weld = created
	end
	local joint = weld :: Weld
	joint.Part0 = root
	joint.Part1 = piece
	joint.C0 = offset
	joint.C1 = CFrame.identity
	piece.CFrame = root.CFrame * offset
	joint.Parent = piece
	piece.Parent = root
end

local function ensurePiece(root: BasePart, name: string, shape: Enum.PartType, size: Vector3): Part
	local existing = root:FindFirstChild(name)
	if existing ~= nil and existing:IsA("Part") then
		existing.Shape = shape
		existing.Size = size
		return existing
	end
	if existing ~= nil then
		existing:Destroy()
	end
	local part = Instance.new("Part")
	part.Name = name
	part.Shape = shape
	part.Size = size
	return part
end

--[[
	Creates (or refreshes) the form collider pieces on the root (server, every spawn; idempotent).
	They start in kid form: the kid pieces collide, the squid piece does not.
]]
function CharacterRig.EnsureFormColliders(root: BasePart): FormColliders
	local names = CharacterRig.ColliderNames
	local groups = CharacterRig.CollisionGroups
	local diameter = 2 * BODY.Radius
	local length = waistLength()
	local waist: Part? = nil
	if length > 1e-3 then
		local piece = ensurePiece(root, names.KidWaist, Enum.PartType.Cylinder, Vector3.new(length, diameter, diameter))
		configurePiece(root, piece, groups.Body, CFrame.new(0, length / 2, 0) * CFrame.Angles(0, 0, math.pi / 2))
		waist = piece
	else
		local stale = root:FindFirstChild(names.KidWaist)
		if stale ~= nil then
			stale:Destroy()
		end
	end
	local top = ensurePiece(root, names.KidTop, Enum.PartType.Ball, Vector3.one * diameter)
	configurePiece(root, top, groups.Body, CFrame.new(0, length, 0))
	local squid = ensurePiece(root, names.Squid, Enum.PartType.Ball, Vector3.one * (2 * SQUID_RADIUS))
	configurePiece(root, squid, groups.Squid, CFrame.new(0, SQUID_CENTRE - ROOT_CENTRE, 0))
	local colliders: FormColliders = { KidWaist = waist, KidTop = top, Squid = squid }
	CharacterRig.SetColliderForm(root, "Kid")
	return colliders
end

-- The collider pieces on a root, or nil when they have not been created / replicated yet.
function CharacterRig.FindFormColliders(root: BasePart): FormColliders?
	local names = CharacterRig.ColliderNames
	local top = root:FindFirstChild(names.KidTop)
	local squid = root:FindFirstChild(names.Squid)
	if top == nil or squid == nil or not top:IsA("BasePart") or not squid:IsA("BasePart") then
		return nil
	end
	local found = root:FindFirstChild(names.KidWaist)
	local waist: BasePart? = if found ~= nil and found:IsA("BasePart") then found else nil
	if waistLength() > 1e-3 and waist == nil then
		return nil
	end
	return {
		KidWaist = waist,
		KidTop = top,
		Squid = squid,
	}
end

--[[
	Makes the form's collider the one that collides (kid: root + waist + top; squid: the squid ball).
	Called by the simulating side (owning client, or the server for bots) in the same step as the form
	change; the pieces that stop colliding also stop being queryable. The root always stays queryable
	(it is the character's handle for spatial queries). No-op without pieces (old rigs, fakes).
]]
function CharacterRig.SetColliderForm(root: BasePart, form: Form)
	local colliders = CharacterRig.FindFormColliders(root)
	if colliders == nil then
		return
	end
	local kid = form ~= "Squid"
	root.CanCollide = kid
	local waist = colliders.KidWaist
	if waist ~= nil then
		waist.CanCollide = kid
		waist.CanQuery = kid
	end
	colliders.KidTop.CanCollide = kid
	colliders.KidTop.CanQuery = kid
	colliders.Squid.CanCollide = not kid
	colliders.Squid.CanQuery = not kid
end

-- The form whose collider currently collides (the root collides only in kid form).
function CharacterRig.GetColliderForm(root: BasePart): Form
	return if root.CanCollide then "Kid" else "Squid"
end

--[[
	Applies the rig rules to a character model (players' and bots'). Returns the root part, or nil
	when the model has none. Parts added later (accessories) must go through ConfigureDescendant.
]]
function CharacterRig.ConfigureCharacter(model: Model): BasePart?
	local root = CharacterRig.FindRoot(model)
	if root == nil then
		return nil
	end
	CharacterRig.ConfigureRoot(root)
	for _, descendant in model:GetDescendants() do
		CharacterRig.ConfigureDescendant(root, descendant)
	end
	CharacterRig.EnsureFormColliders(root)
	model.PrimaryPart = root
	return root
end

-- True for Roblox's default character animation script (removed from gameplay characters).
function CharacterRig.IsDefaultAnimateScript(instance: Instance): boolean
	return instance.Name == CharacterRig.DefaultAnimateName and instance:IsA("LuaSourceContainer")
end

-- Rig rules for one descendant of a character (used for late-loading accessories too).
function CharacterRig.ConfigureDescendant(root: BasePart, descendant: Instance)
	if descendant:IsA("BasePart") then
		if descendant ~= root and not CharacterRig.IsColliderPart(descendant) then
			CharacterRig.ConfigureVisualPart(descendant)
		end
	elseif descendant:IsA("Humanoid") then
		CharacterRig.NeutraliseHumanoid(descendant)
	elseif CharacterRig.IsDefaultAnimateScript(descendant) and descendant.Parent == root.Parent then
		-- The hidden gameplay character never animates (the puppet does): no animation work on the
		-- owner, no replicated animation tracks (Chat 06B, requested by Chat 18B).
		descendant:Destroy()
	end
end

-- True once the server's rig rules have replicated (the client waits for this before driving).
function CharacterRig.IsConfigured(model: Model): boolean
	local root = CharacterRig.FindRoot(model)
	if root == nil then
		return false
	end
	local expected = CharacterRig.GetColliderSize()
	if (root.Size - expected).Magnitude > 1e-3 then
		return false
	end
	if CharacterRig.FindFormColliders(root) == nil then
		return false
	end
	local humanoid = model:FindFirstChildOfClass("Humanoid")
	return humanoid == nil or humanoid.EvaluateStateMachine == false
end

--[[
	Creates (or reuses) the driver constraints on the root for the side that simulates it.
]]
function CharacterRig.AttachDriver(root: BasePart): DriverParts
	local names = CharacterRig.DriverNames
	local attachment = root:FindFirstChild(names.Attachment)
	if attachment == nil or not attachment:IsA("Attachment") then
		local created = Instance.new("Attachment")
		created.Name = names.Attachment
		created.Parent = root
		attachment = created
	end
	local att = attachment :: Attachment

	local antiGravity = root:FindFirstChild(names.AntiGravity)
	if antiGravity == nil or not antiGravity:IsA("VectorForce") then
		local created = Instance.new("VectorForce")
		created.Name = names.AntiGravity
		created.Attachment0 = att
		created.RelativeTo = Enum.ActuatorRelativeTo.World
		created.ApplyAtCenterOfMass = true
		created.Parent = root
		antiGravity = created
	end
	local force = antiGravity :: VectorForce
	force.Force = Vector3.new(0, root.AssemblyMass * Workspace.Gravity, 0)
	force.Enabled = true

	local align = root:FindFirstChild(names.Align)
	if align == nil or not align:IsA("AlignOrientation") then
		local created = Instance.new("AlignOrientation")
		created.Name = names.Align
		created.Mode = Enum.OrientationAlignmentMode.OneAttachment
		created.Attachment0 = att
		created.RigidityEnabled = true
		created.Parent = root
		align = created
	end
	local orientation = align :: AlignOrientation
	local _, yaw, _ = root.CFrame:ToOrientation()
	orientation.CFrame = CFrame.Angles(0, yaw, 0)
	orientation.Enabled = true

	--[[
		Chat 06B, INKWAVE "while grounded, push-outs are horizontal only": a vertical-line velocity
		constraint the driver enables while grounded (LineVelocity = the vertical velocity it writes).
		Without it the solver answers the round collider meeting an edge above the step height (a rail,
		low cover) by sliding the body up and over it; with the vertical held the edge can only push
		back, like a wall.
	]]
	local hold = root:FindFirstChild(names.Hold)
	if hold == nil or not hold:IsA("LinearVelocity") then
		local created = Instance.new("LinearVelocity")
		created.Name = names.Hold
		created.Attachment0 = att
		created.RelativeTo = Enum.ActuatorRelativeTo.World
		created.VelocityConstraintMode = Enum.VelocityConstraintMode.Line
		created.LineDirection = Vector3.yAxis
		created.Parent = root
		hold = created
	end
	local holdHeight = hold :: LinearVelocity
	holdHeight.MaxForce = root.AssemblyMass * BODY.GroundHoldMaxAcceleration
	holdHeight.LineVelocity = 0
	holdHeight.Enabled = false

	return { Attachment = att, AntiGravity = force, Align = orientation, Hold = holdHeight }
end

function CharacterRig.DetachDriver(parts: DriverParts)
	parts.Hold:Destroy()
	parts.Align:Destroy()
	parts.AntiGravity:Destroy()
	parts.Attachment:Destroy()
end

--[[
	A minimal gameplay character for bots: just the root collider (visuals are client-side puppets,
	Chat 18). The root is slightly visible so bots show up in greybox playtests.
]]
function CharacterRig.BuildBotCharacter(name: string): Model
	local model = Instance.new("Model")
	model.Name = name
	local root = Instance.new("Part")
	root.Name = CharacterRig.RootName
	root.Anchored = false
	root.Transparency = 0.25
	root.Color = Color3.fromRGB(245, 245, 245)
	root.Material = Enum.Material.SmoothPlastic
	CharacterRig.ConfigureRoot(root)
	root.Parent = model
	model.PrimaryPart = root
	return model
end

return CharacterRig
