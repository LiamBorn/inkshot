--!strict
--[[
	Particles — pooled, colour-banked ParticleEmitters for FXController.

	ParticleEmitter Color / Size / Transparency apply to particles already alive, so each ink colour
	gets its own BANK: one Attachment on the FX anchor part with one emitter per style (created on
	first use). Emission is per call: the bank attachment is moved to the effect position and
	oriented so its +Y is the emission direction, the emit-time properties (Speed, SpreadAngle) are
	set, then Emit(n) spawns the particles in world space (LockedToPart off). One bank serves every
	effect of its colour in a frame, so the instance count is bounded by colours x styles; the least
	recently used bank is destroyed beyond `maxBanks`.
	Owner: Chat 19.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)

type StyleSpec = FXConfig.StyleSpec

type Bank = {
	Key: string,
	Color: Color3,
	Attachment: Attachment,
	Emitters: { [string]: ParticleEmitter },
	LastUsed: number,
}

export type Stats = {
	Banks: number,
	Emitters: number,
	Emitted: number, -- particles requested since creation
	Calls: number, -- Emit calls
	Evicted: number,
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
	SetMaxBanks: (self: Particles, maxBanks: number) -> (),
	SetTimeScale: (self: Particles, scale: number) -> (),
	GetStats: (self: Particles) -> Stats,
	Clear: (self: Particles) -> (),
	Destroy: (self: Particles) -> (),
	_anchor: BasePart,
	_banks: { [string]: Bank },
	_bankCount: number,
	_maxBanks: number,
	_timeScale: number,
	_stats: Stats,
	_clock: () -> number,
}

local STYLES = FXConfig.Styles :: { [string]: StyleSpec }
local WHITE = Color3.new(1, 1, 1)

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

function Particles.new(anchor: BasePart, maxBanks: number, clock: (() -> number)?): Particles
	local self = setmetatable({}, Particles) :: any
	self._anchor = anchor
	self._banks = {}
	self._bankCount = 0
	self._maxBanks = math.max(1, maxBanks)
	self._timeScale = 1
	self._stats = { Banks = 0, Emitters = 0, Emitted = 0, Calls = 0, Evicted = 0 }
	self._clock = clock or os.clock
	return self :: Particles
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
		bank.Attachment:Destroy()
	end
end

local function bankFor(self: Particles, color: Color3): Bank
	local key = colorKey(color)
	local bank = self._banks[key]
	if bank == nil then
		while self._bankCount >= self._maxBanks do
			evictOldest(self)
		end
		local attachment = Instance.new("Attachment")
		attachment.Name = "Bank_" .. key
		attachment.Parent = self._anchor
		bank = { Key = key, Color = color, Attachment = attachment, Emitters = {}, LastUsed = self._clock() }
		self._banks[key] = bank
		self._bankCount += 1
	end
	local found = bank :: Bank
	found.LastUsed = self._clock()
	return found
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
	local emitter: ParticleEmitter? = bank.Emitters[style]
	if emitter == nil then
		local created = buildEmitter(style, spec, bank.Color, self._timeScale)
		created.Parent = bank.Attachment
		bank.Emitters[style] = created
		self._stats.Emitters += 1
		emitter = created
	end
	local e = emitter :: ParticleEmitter
	bank.Attachment.WorldCFrame = orientedAt(position, direction)
	e.Speed = NumberRange.new(speed[1], math.max(speed[1], speed[2]))
	local half = math.clamp(spread, 0, 180)
	e.SpreadAngle = Vector2.new(half, half)
	e:Emit(math.floor(count))
	self._stats.Emitted += math.floor(count)
	self._stats.Calls += 1
	return true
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
		for _, emitter in bank.Emitters do
			emitter.TimeScale = self._timeScale
		end
	end
end

function Particles.GetStats(self: Particles): Stats
	local emitters = 0
	for _, bank in self._banks do
		for _ in bank.Emitters do
			emitters += 1
		end
	end
	return {
		Banks = self._bankCount,
		Emitters = emitters,
		Emitted = self._stats.Emitted,
		Calls = self._stats.Calls,
		Evicted = self._stats.Evicted,
	}
end

function Particles.Clear(self: Particles)
	for _, bank in self._banks do
		bank.Attachment:Destroy()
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
