--!strict
--[[
	Particles — pooled, colour-banked ParticleEmitters for FXController.

	ParticleEmitter Color / Size / Transparency apply to particles already alive, so each ink colour
	gets its own BANK of emitters (one per style, created on first use). Emission is per call: an
	attachment on the FX anchor part is moved to the effect position and oriented so its +Y is the
	emission direction, the emit-time properties (Speed, SpreadAngle) are set, then Emit(n) spawns the
	particles in world space (LockedToPart off). The least recently used bank is destroyed beyond
	`maxBanks`.
	(2026-10-08, reference/particle_slots) Emit() places its particles where the emitter is when the
	frame DRAWS, not at the call: a bank that moved its one attachment between two emissions of a frame
	drew both on the second spot. So a bank holds SLOTS (an Attachment with its own emitters): an
	emission takes a slot that has not emitted this frame (a recipe's lines at one spot share theirs),
	a new one up to `maxSlots`, else the least recently used one (Overflow: those particles stack).
	Step() ends the frame; FXController calls it from RunService.PreRender, the last Lua before the
	frame draws, so every emission between two draws counts as one frame.
	Owner: Chat 19.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)

type StyleSpec = FXConfig.StyleSpec

type Slot = {
	Attachment: Attachment,
	Emitters: { [string]: ParticleEmitter },
	Styles: { [string]: number }, -- style -> the frame its emitter last emitted in
	Frame: number, -- the frame the slot last emitted in (free again once that frame has drawn)
	CFrame: CFrame, -- where it emitted in that frame
	Used: number, -- emission order: past the cap, the least recently used slot is taken
}

type Bank = {
	Key: string,
	Color: Color3,
	Slots: { Slot },
	LastUsed: number,
}

export type Stats = {
	Banks: number,
	Slots: number, -- emission slots (attachments) over every bank
	Emitters: number,
	Emitted: number, -- particles requested since creation
	Calls: number, -- Emit calls
	Evicted: number,
	Overflow: number, -- emissions past a bank's slot cap in one frame (drawn at a reused slot's spot)
}

export type Particles = {
	Emit: (
		self: Particles,
		style: string,
		position: Vector3,
		direction: Vector3,
		color: Color3,
		count: number,
		speed: { number },
		spread: number
	) -> boolean,
	Step: (self: Particles) -> (),
	SetMaxBanks: (self: Particles, maxBanks: number) -> (),
	SetTimeScale: (self: Particles, scale: number) -> (),
	GetStats: (self: Particles) -> Stats,
	Clear: (self: Particles) -> (),
	Destroy: (self: Particles) -> (),
	_anchor: BasePart,
	_banks: { [string]: Bank },
	_bankCount: number,
	_maxBanks: number,
	_maxSlots: number,
	_frame: number,
	_uses: number,
	_timeScale: number,
	_stats: Stats,
	_clock: () -> number,
}

local STYLES = FXConfig.Styles :: { [string]: StyleSpec }
local WHITE = Color3.new(1, 1, 1)
local MAX_SLOTS = 16 -- spots one ink colour emits at in one frame (a shotgun's impacts, a death burst + its ring)

local Particles = {}
Particles.__index = Particles

local function numberSequence(points: { { number } }): NumberSequence
	local keypoints = {}
	for _, point in points do
		table.insert(keypoints, NumberSequenceKeypoint.new(point[1], point[2]))
	end
	return NumberSequence.new(keypoints)
end

local function colorKey(color: Color3): string
	return string.format(
		"%d_%d_%d",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

-- A frame whose +Y is `direction` (any unit vector), at `position`.
local function orientedAt(position: Vector3, direction: Vector3): CFrame
	local up = if direction.Magnitude > 1e-4 then direction.Unit else Vector3.yAxis
	local reference = if math.abs(up.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis
	local right = up:Cross(reference).Unit
	return CFrame.fromMatrix(position, right, up)
end

local function buildEmitter(style: string, spec: StyleSpec, color: Color3, timeScale: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = style
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.Texture = spec.Texture
	emitter.Size = numberSequence(spec.Size)
	emitter.Transparency = numberSequence(spec.Transparency)
	if spec.Squash then
		emitter.Squash = numberSequence(spec.Squash)
	end
	emitter.Lifetime = NumberRange.new(spec.Lifetime[1], spec.Lifetime[2])
	emitter.Acceleration = spec.Acceleration
	emitter.Drag = spec.Drag
	emitter.LightEmission = spec.LightEmission
	emitter.LightInfluence = spec.LightInfluence
	emitter.Brightness = spec.Brightness
	emitter.Orientation = (Enum.ParticleOrientation :: any)[spec.Orientation]
	emitter.ZOffset = spec.ZOffset
	emitter.EmissionDirection = Enum.NormalId.Top
	emitter.LockedToPart = false
	emitter.TimeScale = timeScale
	if spec.RotSpeed then
		emitter.RotSpeed = NumberRange.new(spec.RotSpeed[1], spec.RotSpeed[2])
	end
	if spec.Rotation then
		emitter.Rotation = NumberRange.new(spec.Rotation[1], spec.Rotation[2])
	end
	local tint = spec.FixedColor or color:Lerp(WHITE, spec.WhiteMix)
	emitter.Color = ColorSequence.new(tint)
	return emitter
end

-- `maxSlots` (default 16): slots per bank, i.e. spots one colour emits at in one frame before they stack.
function Particles.new(anchor: BasePart, maxBanks: number, clock: (() -> number)?, maxSlots: number?): Particles
	local self = setmetatable({}, Particles) :: any
	self._anchor = anchor
	self._banks = {}
	self._bankCount = 0
	self._maxBanks = math.max(1, maxBanks)
	self._maxSlots = math.max(1, math.floor(maxSlots or MAX_SLOTS))
	self._frame = 0
	self._uses = 0
	self._timeScale = 1
	self._stats = { Banks = 0, Slots = 0, Emitters = 0, Emitted = 0, Calls = 0, Evicted = 0, Overflow = 0 }
	self._clock = clock or os.clock
	return self :: Particles
end

local function destroyBank(bank: Bank)
	for _, slot in bank.Slots do
		slot.Attachment:Destroy()
	end
	table.clear(bank.Slots)
end

local function evictOldest(self: Particles)
	local oldestKey: string? = nil
	local oldestTime = math.huge
	for key, bank in self._banks do
		if bank.LastUsed < oldestTime then
			oldestTime = bank.LastUsed
			oldestKey = key
		end
	end
	if oldestKey then
		local bank = self._banks[oldestKey]
		self._banks[oldestKey] = nil
		self._bankCount -= 1
		self._stats.Evicted += 1
		destroyBank(bank)
	end
end

local function bankFor(self: Particles, color: Color3): Bank
	local key = colorKey(color)
	local bank = self._banks[key]
	if bank == nil then
		while self._bankCount >= self._maxBanks do
			evictOldest(self)
		end
		bank = { Key = key, Color = color, Slots = {}, LastUsed = self._clock() }
		self._banks[key] = bank
		self._bankCount += 1
	end
	local found = bank :: Bank
	found.LastUsed = self._clock()
	return found
end

--[[
	The slot of `bank` that emits `style` at `cframe` this frame: one that already emitted at exactly
	that spot this frame but not that style (the lines of one recipe share it), else one that has not
	emitted this frame (preferring one that already holds the style's emitter), else a new one up to the
	cap, else the least recently used one (Overflow: its earlier emission this frame draws here too).
]]
local function slotFor(self: Particles, bank: Bank, style: string, cframe: CFrame): Slot
	local frame = self._frame
	local free: Slot? = nil
	local oldest: Slot? = nil
	for _, slot in bank.Slots do
		if slot.Frame == frame then
			if slot.CFrame == cframe and slot.Styles[style] ~= frame then
				return slot
			end
		elseif free == nil or ((free :: Slot).Emitters[style] == nil and slot.Emitters[style] ~= nil) then
			free = slot
		end
		if oldest == nil or slot.Used < (oldest :: Slot).Used then
			oldest = slot
		end
	end
	if free ~= nil then
		return free :: Slot
	end
	if oldest == nil or #bank.Slots < self._maxSlots then
		local attachment = Instance.new("Attachment")
		attachment.Name = "Bank_" .. bank.Key .. "#" .. (#bank.Slots + 1)
		attachment.Parent = self._anchor
		local created: Slot = {
			Attachment = attachment,
			Emitters = {},
			Styles = {},
			Frame = -1,
			CFrame = CFrame.identity,
			Used = 0,
		}
		table.insert(bank.Slots, created)
		return created
	end
	self._stats.Overflow += 1
	return oldest :: Slot
end

--[[
	Emits `count` particles of `style` at `position`, spraying around `direction` (+-spread/2 degrees
	cone; SpreadAngle semantics) with speeds in `speed` = { min, max }. Returns false for an unknown
	style or a zero count.
]]
function Particles.Emit(
	self: Particles,
	style: string,
	position: Vector3,
	direction: Vector3,
	color: Color3,
	count: number,
	speed: { number },
	spread: number
): boolean
	local spec = STYLES[style]
	if spec == nil or count <= 0 then
		return false
	end
	local bank = bankFor(self, color)
	local cframe = orientedAt(position, direction)
	local slot = slotFor(self, bank, style, cframe)
	local emitter: ParticleEmitter? = slot.Emitters[style]
	if emitter == nil then
		local created = buildEmitter(style, spec, bank.Color, self._timeScale)
		created.Parent = slot.Attachment
		slot.Emitters[style] = created
		self._stats.Emitters += 1
		emitter = created
	end
	local e = emitter :: ParticleEmitter
	slot.Attachment.WorldCFrame = cframe
	slot.Frame = self._frame
	slot.CFrame = cframe
	slot.Styles[style] = self._frame
	self._uses += 1
	slot.Used = self._uses
	e.Speed = NumberRange.new(speed[1], math.max(speed[1], speed[2]))
	local half = math.clamp(spread, 0, 180)
	e.SpreadAngle = Vector2.new(half, half)
	e:Emit(math.floor(count))
	self._stats.Emitted += math.floor(count)
	self._stats.Calls += 1
	return true
end

-- Ends the frame: every slot may move again (what it emitted was placed when the frame drew).
-- FXController calls it once per frame from RunService.PreRender.
function Particles.Step(self: Particles)
	self._frame += 1
end

function Particles.SetMaxBanks(self: Particles, maxBanks: number)
	self._maxBanks = math.max(1, math.floor(maxBanks))
	while self._bankCount > self._maxBanks do
		evictOldest(self)
	end
end

-- 0 freezes every live particle (screenshots), 1 = normal speed.
function Particles.SetTimeScale(self: Particles, scale: number)
	self._timeScale = math.clamp(scale, 0, 1)
	for _, bank in self._banks do
		for _, slot in bank.Slots do
			for _, emitter in slot.Emitters do
				emitter.TimeScale = self._timeScale
			end
		end
	end
end

function Particles.GetStats(self: Particles): Stats
	local slots = 0
	local emitters = 0
	for _, bank in self._banks do
		for _, slot in bank.Slots do
			slots += 1
			for _ in slot.Emitters do
				emitters += 1
			end
		end
	end
	return {
		Banks = self._bankCount,
		Slots = slots,
		Emitters = emitters,
		Emitted = self._stats.Emitted,
		Calls = self._stats.Calls,
		Evicted = self._stats.Evicted,
		Overflow = self._stats.Overflow,
	}
end

function Particles.Clear(self: Particles)
	for _, bank in self._banks do
		destroyBank(bank)
	end
	table.clear(self._banks)
	self._bankCount = 0
end

function Particles.Destroy(self: Particles)
	self:Clear()
end

-- Exposed for specs.
Particles._colorKey = colorKey
Particles._orientedAt = orientedAt

return Particles
