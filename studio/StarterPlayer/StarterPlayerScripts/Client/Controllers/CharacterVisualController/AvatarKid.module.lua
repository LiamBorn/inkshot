--!strict
--!native
--[[
	AvatarKid — one clone of an avatar template, posed as a puppet's kid form (Chat 18B).

	The clone keeps the template's parts, accessories, clothing and face; every body part is
	anchored with its Motor6D disabled, so AvatarRig.solve + BulkMoveTo place each part exactly in the
	frame the gameplay root moved (accessories are welded to their body part and follow it). The
	clone is re-checked on the client (defence in depth): nothing collides, queries or touches,
	nothing runs, nothing sounds, no name or health display.
	A Cache keeps clones of released puppets per template so a respawn does not re-clone a heavy
	avatar (layered clothing, many accessories).

	(Chat 48) What a new avatar costs on the client is less the clone (2.8-5.2 ms in Studio) than the
	clone entering the Workspace (10-18 ms: its ~16 body parts and ~200 instances) and leaving it again
	(8-15 ms); moving a clone from one Workspace folder to another costs ~0.3 ms. So the cache can keep
	its clones in a hidden holder folder IN the Workspace (Holder): a release and a re-use are moves.
	Warm(template) builds the clone of a template no puppet shows yet (the next round's prebuilt bot
	looks) and lets it enter the holder a few children per frame (Attach, Step's time budget); clones
	the cache drops (Forget, the LRU) leave a few children per frame the same way (Dismantle). Warm
	clones are kept apart from the LRU of released ones: releases never evict them.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local AvatarRig = require(ReplicatedStorage.Shared.Characters.AvatarRig)
local CharacterVisualConfig = require(ReplicatedStorage.Shared.Config.CharacterVisualConfig) -- (2026-10-11)
local GearRig = require(ReplicatedStorage.Shared.Characters.GearRig)
local RigContract = require(ReplicatedStorage.Shared.Characters.RigContract)
local RigSolver = require(ReplicatedStorage.Shared.Characters.RigSolver)

type Skeleton = AvatarRig.Skeleton
type Pose = RigSolver.Pose

local AvatarKid = {}
AvatarKid.__index = AvatarKid

export type AvatarKid = typeof(setmetatable(
	{} :: {
		Template: Model,
		Model: Model,
		Skeleton: Skeleton,
		World: { CFrame }, -- solved world CFrame of every skeleton part (after Solve)
		Head: number,
		UpperTorso: number,
		RightHand: number,
		TankOffset: CFrame, -- tank centre relative to the UpperTorso
		GripOffset: CFrame, -- weapon grip relative to the RightHand
		GripOverride: CFrame?, -- (2026-11-08, R6) this frame's world grip while the carry holds the gun at its anchor (Puppet)
		_gripDrop: number, -- (2026-11-08, R6) the grip's offset down the one-piece arm
		HeadTopOffset: CFrame, -- HeadTop attachment relative to the Head
		ChestOffset: CFrame, -- Chest attachment relative to the UpperTorso
		LeftArm: AvatarRig.ArmChain?, -- (2026-10-11) the free hand's reach to the held gun (Puppet)
		RightArm: AvatarRig.ArmChain?, -- (2026-10-11) the gun hand's reach to the carry anchor (Puppet)
		CarryAnchor: CFrame, -- (2026-10-11) the carried gun's grip relative to the UpperTorso (Kid.CarryAnchor)
		Visible: boolean,
		_hideables: { Instance },
		_pending: { Instance }?, -- (Chat 48) children still outside the model (a chunked entry)
		_pendingIndex: number,
	},
	AvatarKid
))

-- (Chat 48) Options of AvatarKid.newCache; every field is optional (the defaults keep the Chat 18B cache).
export type CacheOptions = {
	-- where idle and warm clones wait, hidden (a folder in the Workspace); nil: released clones are unparented
	Holder: Instance?,
	-- clones built ahead (Warm) kept at most; 0 = no pre-warm
	WarmSize: number?,
	-- seconds of chunked entry / exit work per Step
	FrameBudget: number?,
	-- where a warm clone waits until its first use (out of the map; hidden anyway)
	Park: CFrame?,
	-- builds a clone (default AvatarKid.new; specs inject counters)
	Make: ((template: Model) -> (AvatarKid?, string?))?,
	-- seconds (default os.clock; specs inject a fake clock)
	Clock: (() -> number)?,
}

-- (Chat 48) Counters since the cache was made (Studio DevCommand "AvatarCache").
export type CacheStats = {
	Idle: number, -- released clones kept (LRU)
	Warm: number, -- clones built ahead, not used yet
	Entering: number, -- warm clones still entering the holder
	Doomed: number, -- clones leaving (chunked destroy)
	Hits: number, -- Acquire served by a released clone
	WarmHits: number, -- Acquire served by a warm clone
	Misses: number, -- Acquire had to build a clone (on the spot)
	MissMs: number, -- total ms of those builds
	MaxMissMs: number,
	Warmed: number, -- clones built ahead
	WarmMs: number, -- total ms of those builds (the clone; the entry runs in Step)
	MaxWarmMs: number,
	Steps: number, -- Step calls that did work
	StepMs: number,
	MaxStepMs: number,
	Released: number,
	Evicted: number, -- clones dropped by the LRU of released ones or by a full warm set (the oldest)
	Forgotten: number, -- clones dropped because their template left
	Destroyed: number,
}

export type Cache = {
	Acquire: (self: Cache, template: Model) -> AvatarKid?,
	Release: (self: Cache, avatar: AvatarKid) -> (),
	Forget: (self: Cache, template: Model) -> (),
	Count: (self: Cache) -> number,
	Destroy: (self: Cache) -> (),
	-- (Chat 48) pre-warm and the holder
	Warm: (self: Cache, template: Model) -> (boolean, string?),
	Has: (self: Cache, template: Model) -> boolean,
	Step: (self: Cache) -> boolean,
	IsBusy: (self: Cache) -> boolean,
	SetHolder: (self: Cache, holder: Instance?) -> (),
	GetStats: (self: Cache) -> CacheStats,
}

local DEFAULT_FRAME_BUDGET = 0.002

local ATTR = RigContract.TemplateAttributes
local HALF_PI = math.pi / 2
local HEAD_TOP_MARGIN = 0.3

-- Instances a client clone must never keep (scripts do not run there anyway; defence in depth).
local STRIPPED = { "LuaSourceContainer", "Sound", "ForceField", "ParticleEmitter", "Fire", "Smoke", "Sparkles", "Trail", "Beam", "Light", "BillboardGui", "SurfaceGui", "ClickDetector", "ProximityPrompt", "Animator" }

local function stripped(instance: Instance): boolean
	for _, className in STRIPPED do
		if instance:IsA(className) then
			return true
		end
	end
	return false
end

local function prepareClone(model: Model, body: { [BasePart]: boolean }): { Instance }
	local hideables: { Instance } = {}
	for _, descendant in model:GetDescendants() do
		if not descendant:IsDescendantOf(model) then
			continue
		end
		if stripped(descendant) then
			descendant:Destroy()
		elseif descendant:IsA("BasePart") then
			descendant.CanCollide = false
			descendant.CanQuery = false
			descendant.CanTouch = false
			descendant.Massless = true
			descendant.Anchored = body[descendant] == true
			descendant.LocalTransparencyModifier = 1
			if descendant.Name ~= AvatarRig.RootName then
				table.insert(hideables, descendant)
			end
		elseif descendant:IsA("Decal") then
			-- faces and decals: hidden with their part (their own modifier)
			descendant.LocalTransparencyModifier = 1
			table.insert(hideables, descendant)
		elseif descendant:IsA("Motor6D") then
			descendant.Enabled = false -- every body part is placed directly (anchored)
		elseif descendant:IsA("AnimationConstraint") then
			descendant.Enabled = false
		elseif descendant:IsA("Constraint") or descendant:IsA("NoCollisionConstraint") then
			descendant:Destroy() -- physics-only constraints (ball sockets, rigid accessory links)
		elseif descendant:IsA("Humanoid") then
			descendant.DisplayDistanceType = Enum.HumanoidDisplayDistanceType.None
			descendant.HealthDisplayType = Enum.HumanoidHealthDisplayType.AlwaysOff
			descendant.EvaluateStateMachine = false
			descendant.RequiresNeck = false
			descendant.BreakJointsOnDeath = false
			descendant.AutomaticScalingEnabled = false
		end
	end
	return hideables
end

--[[
	Clones `template` (a finalised avatar template, or any R15 model such as the Mannequin) and
	indexes it. Returns nil + reason when the model is not a complete R15 avatar.
]]
-- (2026-10-11, walk anim polish) The low-ready carry's grip relative to the UpperTorso, scaled to the torso.
local function carryAnchor(torsoSize: Vector3): CFrame
	local anchor = CharacterVisualConfig.Kid.CarryAnchor
	return CFrame.new(torsoSize.X * anchor.Side, torsoSize.Y * anchor.Height, -(torsoSize.Z * 0.5 + anchor.Front))
		* CFrame.fromOrientation(math.rad(anchor.Pitch), math.rad(anchor.Yaw), math.rad(anchor.Roll))
end

function AvatarKid.new(template: Model): (AvatarKid?, string?)
	local model = template:Clone()
	model.Name = RigContract.ModelNames.Kid
	local skeleton, why = AvatarRig.describe(model)
	if skeleton == nil then
		model:Destroy()
		return nil, why
	end
	local missing = AvatarRig.missingParts(skeleton)
	if #missing > 0 then
		model:Destroy()
		return nil, "missing body parts: " .. table.concat(missing, ", ")
	end
	local body: { [BasePart]: boolean } = {}
	for _, part in skeleton.Parts do
		body[part] = true
	end
	local hideables = prepareClone(model, body)
	local root = skeleton.Parts[1]
	root.Transparency = 1
	model.PrimaryPart = root

	local index = skeleton.PartIndex
	-- (2026-11-08, R6; reference/avatar_r6) the one torso and the whole right arm stand in for UpperTorso and RightHand
	local isR6 = skeleton.Rig == "R6"
	local head, upperTorso, rightHand = index.Head, if isR6 then index.Torso else index.UpperTorso, if isR6 then index["Right Arm"] else index.RightHand
	local torsoSize = skeleton.Parts[upperTorso].Size
	local handSize = skeleton.Parts[rightHand].Size
	local headPart = skeleton.Parts[head]
	-- HeadTop: above the highest point of the head and its accessories (template attribute).
	local headCenter = skeleton.Rest[head].Y + skeleton.FeetOffset
	local top = template:GetAttribute(ATTR.TopHeight)
	local topHeight = if type(top) == "number" then math.max(top, headCenter + headPart.Size.Y * 0.5) else headCenter + headPart.Size.Y * 0.5
	local gripDrop = -handSize.Y * (if isR6 then GearRig.GripDropRigid else GearRig.GripDrop)
	local self = setmetatable({
		Template = template,
		Model = model,
		Skeleton = skeleton,
		World = table.clone(skeleton.Rest),
		Head = head,
		UpperTorso = upperTorso,
		RightHand = rightHand,
		TankOffset = CFrame.new(0, GearRig.TankLift, torsoSize.Z * 0.5 + GearRig.TankRadius + GearRig.TankGap),
		GripOffset = CFrame.new(0, gripDrop, 0) * CFrame.Angles(-HALF_PI, 0, 0),
		GripOverride = nil,
		_gripDrop = gripDrop,
		HeadTopOffset = CFrame.new(0, topHeight - headCenter + HEAD_TOP_MARGIN, 0),
		ChestOffset = CFrame.new(0, torsoSize.Y * 0.1, 0),
		LeftArm = AvatarRig.armChain(skeleton, "Left"), -- (2026-10-11)
		RightArm = AvatarRig.armChain(skeleton, "Right"),
		CarryAnchor = carryAnchor(torsoSize),
		Visible = false,
		_hideables = hideables,
		_pending = nil,
		_pendingIndex = 1,
	}, AvatarKid)
	return self :: AvatarKid, nil
end

-- (Chat 48) Entry order: the root, the other body parts, the rest, the Humanoid, then accessories (their
-- welds join body parts that are already in).
local function entryRank(child: Instance, root: BasePart): number
	if child == root then
		return 0
	elseif child:IsA("BasePart") then
		return 1
	elseif child:IsA("Humanoid") then
		return 3
	elseif child:IsA("Accessory") then
		return 4
	end
	return 2
end

-- (Chat 48) Exit order: the Humanoid first (the rig stops reacting to each part that goes), accessories,
-- the rest, the body parts, the root last.
local function exitRank(child: Instance, root: BasePart): number
	if child:IsA("Humanoid") then
		return 0
	elseif child:IsA("Accessory") then
		return 1
	elseif child == root then
		return 4
	elseif child:IsA("BasePart") then
		return 3
	end
	return 2
end

local function ordered(children: { Instance }, rank: (Instance, BasePart) -> number, root: BasePart): { Instance }
	table.sort(children, function(a: Instance, b: Instance): boolean
		return rank(a, root) < rank(b, root)
	end)
	return children
end

--[[
	(Chat 48) Starts a chunked entry of this (unparented) clone into `parent`: every child waits outside the
	model (cheap while the model is outside the Workspace), the empty model moves to `at` (if given) and
	goes into `parent`; Attach brings the children in a few at a time.
]]
function AvatarKid.BeginAttach(self: AvatarKid, parent: Instance, at: CFrame?)
	local model = self.Model
	if at ~= nil then
		model:PivotTo(at)
	end
	local children = ordered(model:GetChildren(), entryRank, self.Skeleton.Parts[1])
	for _, child in children do
		child.Parent = nil
	end
	self._pending = children
	self._pendingIndex = 1
	model.Parent = parent
end

-- (Chat 48) True while children of a chunked entry still wait outside the model.
function AvatarKid.IsAttaching(self: AvatarKid): boolean
	return self._pending ~= nil
end

--[[
	(Chat 48) Brings waiting children into the model until `clock()` reaches `deadline` (at least one per
	call; nil deadline: all of them). True once the clone is complete again (root restored as PrimaryPart,
	body parts non-colliding: a Humanoid switches CanCollide on for the torso when it joins).
]]
function AvatarKid.Attach(self: AvatarKid, deadline: number?, clock: (() -> number)?): boolean
	local pending = self._pending
	if pending == nil then
		return true
	end
	local now = clock or os.clock
	local model = self.Model
	local index = self._pendingIndex
	while index <= #pending do
		pending[index].Parent = model
		index += 1
		if deadline ~= nil and now() >= deadline then
			break
		end
	end
	self._pendingIndex = index
	if index <= #pending then
		return false
	end
	self._pending = nil
	self._pendingIndex = 1
	model.PrimaryPart = self.Skeleton.Parts[1]
	for _, part in self.Skeleton.Parts do
		if part.CanCollide then
			part.CanCollide = false
		end
	end
	return true
end

--[[
	(Chat 48) Destroys the clone a few children at a time while it is in a DataModel (leaving the Workspace
	costs about as much as entering it), the empty model last; at once when it is unparented. True once
	destroyed.
]]
function AvatarKid.Dismantle(self: AvatarKid, deadline: number?, clock: (() -> number)?): boolean
	local pending = self._pending
	if pending ~= nil then
		-- children of an unfinished entry wait outside the Workspace: cheap
		for index = self._pendingIndex, #pending do
			pending[index]:Destroy()
		end
		self._pending = nil
		self._pendingIndex = 1
	end
	local model = self.Model
	if model.Parent == nil then
		model:Destroy()
		return true
	end
	local now = clock or os.clock
	local children = ordered(model:GetChildren(), exitRank, self.Skeleton.Parts[1])
	for index, child in children do
		child:Destroy()
		if deadline ~= nil and index < #children and now() >= deadline then
			return false
		end
	end
	model:Destroy()
	return true
end

-- Shows/hides every part and decal (LocalTransparencyModifier; written only on change).
function AvatarKid.SetVisible(self: AvatarKid, visible: boolean)
	if self.Visible == visible then
		return
	end
	self.Visible = visible
	local value = if visible then 0 else 1
	for _, instance in self._hideables do
		(instance :: any).LocalTransparencyModifier = value
	end
	if visible then
		-- A Humanoid switches CanCollide on for the torso parts whenever its model enters the
		-- Workspace; puppets never collide (the parts are also in the non-colliding visual group).
		for _, part in self.Skeleton.Parts do
			if part.CanCollide then
				part.CanCollide = false
			end
		end
	end
end

-- Poses the avatar: World[i] = world CFrame of skeleton part i.
function AvatarKid.Solve(self: AvatarKid, pose: Pose, rootCFrame: CFrame)
	AvatarRig.solve(self.Skeleton, pose, rootCFrame, self.World)
	self.GripOverride = nil
	if self.Skeleton.Rig == "R6" then
		-- (2026-11-08) the grip takes the elbow and wrist turn the one-piece arm has no parts for
		self.GripOffset = CFrame.new(0, self._gripDrop, 0) * AvatarRig.rigidGripTurn(pose) * CFrame.Angles(-HALF_PI, 0, 0)
	end
end

-- Appends every body part (root included) and its solved CFrame to the bulk-move lists.
function AvatarKid.Append(self: AvatarKid, parts: { BasePart }, cframes: { CFrame }, count: number): number
	local skeletonParts, world = self.Skeleton.Parts, self.World
	for index = 1, #skeletonParts do
		count += 1
		parts[count] = skeletonParts[index]
		cframes[count] = world[index]
	end
	return count
end

function AvatarKid.GetPart(self: AvatarKid, index: number): BasePart
	return self.Skeleton.Parts[index]
end

function AvatarKid.Destroy(self: AvatarKid)
	local pending = self._pending
	if pending ~= nil then
		for index = self._pendingIndex, #pending do
			pending[index]:Destroy()
		end
		self._pending = nil
		self._pendingIndex = 1
	end
	self.Model:Destroy()
end

--[[
	Clone cache: Acquire returns an idle clone of `template` (or a new one); Release keeps up to
	`maxSize` idle clones in total (oldest dropped first). Forget(template) drops a template's clones
	(the template was replaced or removed).
	(Chat 48, options: CacheOptions) With a Holder, released and warm clones wait hidden in it (a Workspace
	folder: re-use and release are moves, ~0.3 ms, instead of a Workspace entry / exit of 10-18 ms each).
	Warm(template) builds a clone ahead (up to WarmSize, the oldest dropped beyond; never evicted by
	releases; Acquire takes it after the released ones); with a Holder it enters a few children per Step
	(FrameBudget seconds of work per call), and clones the cache drops (LRU, Forget, released after their
	template was forgotten) leave the same way. Without a Holder everything behaves as before (unparented
	clones, destroyed at once).
]]
function AvatarKid.newCache(maxSize: number, options: CacheOptions?): Cache
	assert(type(maxSize) == "number" and maxSize >= 0, "AvatarKid.newCache: maxSize must be a number >= 0")
	local opts: CacheOptions = options or {}
	local warmSize = opts.WarmSize or 0
	local frameBudget = opts.FrameBudget or DEFAULT_FRAME_BUDGET
	local park = opts.Park
	local make: (template: Model) -> (AvatarKid?, string?) = if opts.Make ~= nil then opts.Make else AvatarKid.new
	local clock: () -> number = if opts.Clock ~= nil then opts.Clock else os.clock
	local holder: Instance? = opts.Holder
	assert(type(warmSize) == "number" and warmSize >= 0, "AvatarKid.newCache: WarmSize must be a number >= 0")
	assert(type(frameBudget) == "number" and frameBudget > 0, "AvatarKid.newCache: FrameBudget must be > 0")

	local idle: { AvatarKid } = {} -- released clones, oldest first (LRU)
	local warm: { AvatarKid } = {} -- built ahead, oldest first
	local doomed: { AvatarKid } = {} -- leaving, oldest first
	-- templates whose clones are never wanted again (Forget); weak keys: destroyed templates go
	local forgotten: { [Model]: boolean } = setmetatable({}, { __mode = "k" }) :: any
	local stats: CacheStats = {
		Idle = 0,
		Warm = 0,
		Entering = 0,
		Doomed = 0,
		Hits = 0,
		WarmHits = 0,
		Misses = 0,
		MissMs = 0,
		MaxMissMs = 0,
		Warmed = 0,
		WarmMs = 0,
		MaxWarmMs = 0,
		Steps = 0,
		StepMs = 0,
		MaxStepMs = 0,
		Released = 0,
		Evicted = 0,
		Forgotten = 0,
		Destroyed = 0,
	}
	local cache = {} :: Cache

	-- A clone the cache drops: at once while it is unparented, else a few children per Step (out of a
	-- puppet into the holder first: a move).
	local function doom(avatar: AvatarKid)
		local model = avatar.Model
		if model.Parent == nil and avatar._pending == nil then
			avatar:Destroy()
			stats.Destroyed += 1
			return
		end
		if holder ~= nil and model.Parent ~= nil and model.Parent ~= holder then
			model.Parent = holder
		end
		table.insert(doomed, avatar)
	end

	local function busy(): boolean
		if #doomed > 0 then
			return true
		end
		for _, avatar in warm do
			if avatar._pending ~= nil then
				return true
			end
		end
		return false
	end

	function cache.Acquire(_self: Cache, template: Model): AvatarKid?
		for index = #idle, 1, -1 do
			local avatar = idle[index]
			if avatar.Template == template then
				table.remove(idle, index)
				stats.Hits += 1
				return avatar
			end
		end
		for index, avatar in warm do
			if avatar.Template == template then
				table.remove(warm, index)
				avatar:Attach(nil, clock) -- an unfinished chunked entry completes now
				stats.WarmHits += 1
				return avatar
			end
		end
		local started = clock()
		local avatar = make(template)
		local ms = (clock() - started) * 1000
		stats.Misses += 1
		stats.MissMs += ms
		stats.MaxMissMs = math.max(stats.MaxMissMs, ms)
		return avatar
	end

	function cache.Release(_self: Cache, avatar: AvatarKid)
		avatar:SetVisible(false)
		stats.Released += 1
		if maxSize <= 0 or forgotten[avatar.Template] then
			-- never acquired again (its template left the folder)
			if forgotten[avatar.Template] then
				stats.Forgotten += 1
			end
			doom(avatar)
			return
		end
		avatar.Model.Parent = holder -- (Chat 48) a move inside the Workspace with a holder; unparented without
		table.insert(idle, avatar)
		while #idle > maxSize do
			local oldest = table.remove(idle, 1) :: AvatarKid
			stats.Evicted += 1
			doom(oldest)
		end
	end

	function cache.Forget(_self: Cache, template: Model)
		forgotten[template] = true
		for index = #idle, 1, -1 do
			local avatar = idle[index]
			if avatar.Template == template then
				table.remove(idle, index)
				stats.Forgotten += 1
				doom(avatar)
			end
		end
		for index = #warm, 1, -1 do
			local avatar = warm[index]
			if avatar.Template == template then
				table.remove(warm, index)
				stats.Forgotten += 1
				doom(avatar)
			end
		end
	end

	function cache.Has(_self: Cache, template: Model): boolean
		for _, avatar in idle do
			if avatar.Template == template then
				return true
			end
		end
		for _, avatar in warm do
			if avatar.Template == template then
				return true
			end
		end
		return false
	end

	--[[
		Builds a clone of `template` ahead of its first use. Returns false + reason ("Disabled", "Forgotten",
		"Cached": a clone exists already, or the clone's own reason). At WarmSize the oldest warm clone goes
		first (a look of the current round this client never showed: a lobby player never streams bots in).
	]]
	function cache.Warm(_self: Cache, template: Model): (boolean, string?)
		if warmSize <= 0 then
			return false, "Disabled"
		end
		if forgotten[template] then
			return false, "Forgotten"
		end
		if cache:Has(template) then
			return false, "Cached"
		end
		local started = clock()
		local avatar, why = make(template)
		if avatar == nil then
			return false, why
		end
		while #warm >= warmSize do
			local oldest = table.remove(warm, 1) :: AvatarKid
			stats.Evicted += 1
			doom(oldest)
		end
		if holder ~= nil then
			avatar:BeginAttach(holder, park)
		end
		table.insert(warm, avatar)
		local ms = (clock() - started) * 1000
		stats.Warmed += 1
		stats.WarmMs += ms
		stats.MaxWarmMs = math.max(stats.MaxWarmMs, ms)
		return true, nil
	end

	-- One frame of chunked work (FrameBudget): warm clones entering first, then clones leaving.
	function cache.Step(_self: Cache): boolean
		if not busy() then
			return false
		end
		local started = clock()
		local deadline = started + frameBudget
		for _, avatar in warm do
			if avatar._pending ~= nil then
				avatar:Attach(deadline, clock)
				if clock() >= deadline then
					break
				end
			end
		end
		while #doomed > 0 and clock() < deadline do
			if doomed[1]:Dismantle(deadline, clock) then
				table.remove(doomed, 1)
				stats.Destroyed += 1
			end
		end
		local ms = (clock() - started) * 1000
		stats.Steps += 1
		stats.StepMs += ms
		stats.MaxStepMs = math.max(stats.MaxStepMs, ms)
		return busy()
	end

	function cache.IsBusy(_self: Cache): boolean
		return busy()
	end

	function cache.SetHolder(_self: Cache, newHolder: Instance?)
		holder = newHolder
	end

	function cache.Count(_self: Cache): number
		return #idle + #warm
	end

	function cache.GetStats(_self: Cache): CacheStats
		local copy = table.clone(stats)
		copy.Idle = #idle
		copy.Warm = #warm
		local entering = 0
		for _, avatar in warm do
			if avatar._pending ~= nil then
				entering += 1
			end
		end
		copy.Entering = entering
		copy.Doomed = #doomed
		return copy
	end

	function cache.Destroy(_self: Cache)
		for _, list in { idle, warm, doomed } do
			for _, avatar in list do
				avatar:Destroy()
			end
			table.clear(list)
		end
	end

	return cache
end

return AvatarKid
