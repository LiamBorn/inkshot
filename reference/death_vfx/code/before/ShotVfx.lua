--!strict
--[[
	ShotVfx — the ink shot look for ProjectileRenderer (2026-10-08, the user's VFX pack commSplats2 + reference
	video; tuning in Shared/Config/ShotVfxConfig, notes in reference/shot_vfx/CHANGES.md):
	  * a round = the pack's trail ("TrailUno") behind a smaller copy of the old ink blob (the head); it sheds
	    ink-mesh drips (the same sphere mesh, small) that fall and pop on the floor;
	  * an impact on a surface = the pack's ground splat ("ChocoVFX": a splat flipbook lying on the surface, the
	    same flipbook facing the camera, teardrops) + a few ink-mesh globs thrown out of it; on a body = the
	    pack's burst Part (swirl ring, splat, sparks, specks) + globs thrown back toward the shooter;
	  * a charger shot = a straight ribbon in the trail's style (head at the target) that thins and fades,
	    dripping along its length.
	(all guns and utilities, 2026-10-08, the user's follow-up) the same look everywhere else:
	  * every shot = a muzzle splash where its rounds leave (the burst splat, small and fast + teardrops + globs;
	    the renderer groups a shotgun's pellets into one bigger splash);
	  * big impacts (bombs, specials, rockets) add the burst Part's swirl, specks and sparks to their splat;
	  * the charger's charge = an ink orb gathering at the muzzle (Orb, refreshed every frame while it charges);
	  * grenades, rockets and the Ink Tempest canister trail ink (Carry / Drop: a pooled carrier that follows
	    them, the round trail's look) and drop drips; the Tidal Slam throws a ring of globs (Ring).
	(teleport, 2026-10-09) the Super Jump (MapController's JumpMarkers drives it through ProjectileRenderer):
	  * PlaySet: any ShotVfxConfig.Sets set at a spot (the teardrops along the jump's arc, the flat swirl ripple);
	  * Field: an area of rising ink refreshed every frame (the landing marker: an ink column of beams with
	    teardrops and specks climbing it from a ring; rate emitters on a pooled part that never moves fast);
	  * Drip styles (ShotVfxConfig.DripStyles): the jumper's goo.
	Particles come from colour x size BANKS: ParticleEmitter Color / Size apply to live particles, so a bank is
	one ink colour at one size (ShotVfxConfig.Impact.Buckets); the least recently used bank goes beyond the
	tier's MaxBanks. Emit() places its particles where the emitter is when the frame renders (2026-10-08, seen
	in Studio: two emits from one attachment moved in between land on the second spot), so a bank holds SLOTS
	(an attachment with the set's emitters): each impact takes a slot nobody used this frame, moves it there
	(+Y = the emission axis) and emits (LockedToPart off: the particles stay in the world). Drips and globs are
	pooled Parts the renderer moves with its BulkMoveTo lists (Step appends them).
	Textures with a ShotVfxConfig.Fallbacks entry are drawn with the pack's art and swap to their fallback only
	when the client's preload (through an emitter) reports a failure.
	Purely cosmetic: it never paints, damages or decides anything.

		ShotVfx.new(options) -> ShotVfx
		vfx:DecorateRound(part)                         -- once per pooled round part (trail, disabled)
		vfx:PrepareRound(part, radius, color)           -- per spawn: trail width / colours, head shown
		vfx:StartTrail(part, cframe)                    -- the round's first drawn frame
		vfx:RetireRound(part, finish?)                  -- head hidden at `finish`, trail fades, then
		                                                   options.ReleaseRound(part)
		vfx:Drip(position, velocity, color, width, style?) -> boolean
		vfx:Impact(position, normal, color, size, body?) -> boolean
		vfx:Beam(from, to, color, width)
		vfx:Muzzle(position, direction, color, rounds?, scale?) -> boolean
		vfx:Orb(key, position, size, color)             -- every frame while it should show
		vfx:Carry(key, position, color, preset)  vfx:Drop(key)   -- ink trail following something (Trails presets)
		vfx:Ring(center, radius, color) -> boolean
		vfx:Globs(position, direction, color, count, scale?, speed?, spread?, land?) -> number   -- (VFX audit)
		vfx:PlaySet(position, direction, color, set, scale?, range?) -> boolean
		vfx:Field(key, position, radius, color, preset)  -- every frame while it should show (Fields presets)
		vfx:Step(dt, parts, cframes)                    -- appends this frame's moves to the BulkMoveTo lists
		vfx:SetTier(tier)  vfx:SetTextureOk(texture, ok)  vfx:Clear()  vfx:GetStats()  vfx:Destroy()
	Pure helpers (specs): sequence, inkSequence, scaleFor, bucketFor, coneDirection, scaleCount, paintTint.
	(paint match, 2026-10-09) Every ink colour (particles, trails, ribbons, field beams) is the paint tint
	(ShotVfxConfig.PaintLook) at Brightness x PaintLook.Scale, unlit: it renders like the ground paint.
	(squid, 2026-10-08) an emitter's Sheen mixes that tint toward white (pale rings on a squid's own ink); Globs'
	`land` ends each glob where it falls back through the surface it burst out of.
	Owner: shot VFX.
]]

local ContentProvider = game:GetService("ContentProvider")
local ReplicatedStorage = game:GetService("ReplicatedStorage")

local ShotVfxConfig = require(ReplicatedStorage.Shared.Config.ShotVfxConfig)

type EmitterSpec = ShotVfxConfig.EmitterSpec
type FallbackSpec = ShotVfxConfig.FallbackSpec
type TierSpec = ShotVfxConfig.TierSpec
type Points = ShotVfxConfig.Points

export type Options = {
	Parent: Instance, -- holds the emitter anchor and the pooled drips / globs / beams
	ReleaseRound: ((part: BasePart) -> ())?, -- a retired round part goes back to the renderer's pool
	Camera: (() -> Vector3?)?, -- the camera position (distance culling); nil = never cull
	-- the first solid point on a segment (drips land there); nil = drips fall until their life ends
	Ground: ((origin: Vector3, displacement: Vector3) -> Vector3?)?,
	Random: Random?,
	Tier: string?,
	Preload: boolean?, -- false: no ContentProvider check (specs call SetTextureOk themselves)
}

export type Stats = {
	Tier: string,
	Impacts: number, -- impacts played
	Lite: number, -- impacts over the frame budget (flat splat only)
	Culled: number, -- impacts too far from the camera
	Drips: number, -- live drips
	Blobs: number, -- live globs
	Beams: number, -- live charger ribbons
	Retiring: number, -- round parts whose trail is fading out
	Banks: number,
	Slots: number, -- emission slots over every bank
	Emitters: number,
	Emitted: number, -- particles requested since creation
	DripsSpawned: number,
	BlobsSpawned: number,
	Fallbacks: { string }, -- textures currently drawn with their fallback
	Carried: number, -- ink trails following grenades / rockets / canisters / super jumps
	Fields: number, -- (teleport) areas of rising ink showing (Super Jump landing markers)
	Orbs: number, -- charge orbs showing
}

type Slot = {
	Attachment: Attachment,
	Emitters: { [string]: ParticleEmitter },
	Frame: number, -- the Step count it last emitted in (free again once a frame has rendered)
}

type Bank = {
	Key: string,
	Color: Color3,
	Scale: number,
	Slots: { Slot },
	LastUsed: number,
}

type Bit = {
	Part: BasePart,
	Mesh: SpecialMesh,
	Glob: boolean, -- an impact's glob (else a round's drip)
	Position: Vector3,
	Velocity: Vector3,
	Age: number,
	Life: number,
	Size: Vector3, -- mesh scale at full size
	Gravity: number,
	Shrink: number, -- fraction of the life spent shrinking
	FloorY: number?, -- drips: dies at this height (it landed)
	PlaneOrigin: Vector3?, -- surface globs: die behind the hit surface
	PlaneNormal: Vector3?,
}

type Retiring = {
	Part: BasePart,
	Trail: Trail,
	Frame: number, -- Step count when it retired (the trail draws one more frame to the finish)
	Age: number,
	Hold: number,
}

type Carrier = {
	Part: BasePart,
	Trail: Trail,
	Frame: number, -- Step count of its last Carry
	Age: number, -- since it was dropped
	Hold: number,
}

type Orb = {
	Part: BasePart,
	Mesh: SpecialMesh,
	Frame: number,
	SpeckAt: number,
	Phase: number,
}

-- (teleport) an area of rising ink (a Super Jump landing marker): a pooled invisible part with rate emitters at
-- points around a ring and in the middle, and an ink column (beams), refreshed every frame while it shows.
type Field = {
	Part: BasePart,
	Preset: string,
	Points: { Attachment }, -- [1] = the middle, then the ring
	Emitters: { ParticleEmitter },
	Rates: { number }, -- each emitter's particles per second at full strength
	Base: Attachment,
	Top: Attachment,
	Beams: { Beam },
	Color: Color3?,
	Radius: number,
	Frame: number, -- Step count of its last Field call
	Phase: number,
	Age: number, -- seconds since it stopped (fading)
	Hold: number, -- seconds to fade before it pools (its particles' longest life)
}

type BeamFx = {
	Head: Attachment,
	Tail: Attachment,
	Beam: Beam,
	Age: number,
	Duration: number,
	Width: number,
	Live: boolean,
}

export type ShotVfx = {
	DecorateRound: (self: ShotVfx, part: BasePart) -> (),
	PrepareRound: (self: ShotVfx, part: BasePart, radius: number, color: Color3) -> (),
	StartTrail: (self: ShotVfx, part: BasePart, cframe: CFrame) -> (),
	RetireRound: (self: ShotVfx, part: BasePart, finish: Vector3?) -> (),
	Drip: (self: ShotVfx, position: Vector3, velocity: Vector3, color: Color3, width: number, style: string?) -> boolean,
	Impact: (self: ShotVfx, position: Vector3, normal: Vector3, color: Color3, size: number, body: boolean?) -> boolean,
	Beam: (self: ShotVfx, from: Vector3, to: Vector3, color: Color3, width: number) -> (),
	Muzzle: (self: ShotVfx, position: Vector3, direction: Vector3, color: Color3, rounds: number?, scale: number?) -> boolean,
	Orb: (self: ShotVfx, key: string, position: Vector3, size: number, color: Color3) -> (),
	Carry: (self: ShotVfx, key: string, position: Vector3, color: Color3, preset: string) -> (),
	Drop: (self: ShotVfx, key: string) -> (),
	Ring: (self: ShotVfx, center: Vector3, radius: number, color: Color3) -> boolean,
	Globs: (self: ShotVfx, position: Vector3, direction: Vector3, color: Color3, count: number, scale: number?, speed: { number }?, spread: number?) -> number,
	PlaySet: (self: ShotVfx, position: Vector3, direction: Vector3, color: Color3, set: string, scale: number?, range: number?) -> boolean,
	Field: (self: ShotVfx, key: string, position: Vector3, radius: number, color: Color3, preset: string) -> (),
	Step: (self: ShotVfx, dt: number, parts: { BasePart }, cframes: { CFrame }) -> (),
	SetTier: (self: ShotVfx, tier: string) -> (),
	SetTextureOk: (self: ShotVfx, texture: string, ok: boolean) -> (),
	SetTimeScale: (self: ShotVfx, scale: number) -> (),
	Clear: (self: ShotVfx) -> (),
	GetStats: (self: ShotVfx) -> Stats,
	Destroy: (self: ShotVfx) -> (),
}

local CFG = ShotVfxConfig
local PAINT = CFG.PaintLook
local IMPACT = CFG.Impact
local TRAIL = CFG.Trail
local DRIP = CFG.Drip
local BLOB = CFG.Blob
local BEAM = CFG.Beam
local MUZZLE = CFG.Muzzle
local ORB = CFG.Orb
local RING = CFG.Ring
local DRIP_STYLES = CFG.DripStyles :: { [string]: any }
local FIELDS = CFG.Fields :: { [string]: any }
local EMITTERS = CFG.Emitters :: { [string]: EmitterSpec }
local FALLBACKS = CFG.Fallbacks :: { [string]: FallbackSpec }
local HIDDEN = CFrame.new(0, -10000, 0)
local WHITE = Color3.new(1, 1, 1)
local TRAIL_NAME = "InkTrail"
local MAX_POOLED_BITS = 200
local MAX_COLOR_CACHE = 48
local MAX_SLOTS = 16 -- impacts of one colour and size in one frame (a shotgun blast lands ~8)

local ShotVfx = {}

------------------------------------------------------------------------------------------------
-- Pure helpers
------------------------------------------------------------------------------------------------

-- NumberSequence from { time, value, envelope? } points, values and envelopes x `scale`.
function ShotVfx.sequence(points: Points, scale: number?): NumberSequence
	local k = scale or 1
	local keypoints = {}
	for _, point in points do
		table.insert(keypoints, NumberSequenceKeypoint.new(point[1], point[2] * k, (point[3] or 0) * k))
	end
	return NumberSequence.new(keypoints)
end

-- The ink as a ColorSequence: keys { time, mix toward white, value scale }.
function ShotVfx.inkSequence(color: Color3, keys: { { number } }): ColorSequence
	local keypoints = {}
	for _, key in keys do
		local tint = color:Lerp(WHITE, key[2])
		local v = key[3]
		table.insert(keypoints, ColorSequenceKeypoint.new(key[1], Color3.new(tint.R * v, tint.G * v, tint.B * v)))
	end
	return ColorSequence.new(keypoints)
end

-- (paint match, 2026-10-09) The tint an unlit effect needs (at Brightness x PaintLook.Scale) to render like the ground
-- paint of ink `color`: (Gain x ink + Lift) / Scale per channel in linear light, back to sRGB.
function ShotVfx.paintTint(color: Color3): Color3
	local channels = { color.R, color.G, color.B }
	for index, value in channels do
		local linear = if value <= 0.04045 then value / 12.92 else ((value + 0.055) / 1.055) ^ 2.4
		local painted = math.clamp((linear * PAINT.Gain[index] + PAINT.Lift[index]) / PAINT.Scale, 0, 1)
		channels[index] = if painted <= 0.0031308 then painted * 12.92 else 1.055 * painted ^ (1 / 2.4) - 0.055
	end
	return Color3.new(channels[1], channels[2], channels[3])
end

-- The impact's scale (x the pack's size) for a PlayImpact size (paint radius, studs).
function ShotVfx.scaleFor(size: number): number
	if type(size) ~= "number" or size ~= size then
		return IMPACT.ShotScale
	end
	return math.clamp(size / IMPACT.ReferenceSize * IMPACT.ShotScale, IMPACT.MinScale, IMPACT.MaxScale)
end

-- The bank size nearest to `scale`: (index, bucket scale).
function ShotVfx.bucketFor(scale: number): (number, number)
	local best, bestScale, bestGap = 1, IMPACT.Buckets[1], math.huge
	for index, bucket in IMPACT.Buckets do
		local gap = math.abs(math.log(scale / bucket))
		if gap < bestGap then
			best, bestScale, bestGap = index, bucket, gap
		end
	end
	return best, bestScale
end

-- A unit vector within `spread` degrees of `axis` (u1, u2 in [0, 1]: uniform over the cap).
function ShotVfx.coneDirection(axis: Vector3, spread: number, u1: number, u2: number): Vector3
	local up = if axis.Magnitude > 1e-6 then axis.Unit else Vector3.yAxis
	local cosMax = math.cos(math.rad(math.clamp(spread, 0, 180)))
	local cosTheta = 1 - u1 * (1 - cosMax)
	local sinTheta = math.sqrt(math.max(0, 1 - cosTheta * cosTheta))
	local phi = u2 * 2 * math.pi
	local reference = if math.abs(up.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis
	local right = up:Cross(reference).Unit
	local forward = right:Cross(up).Unit
	return (up * cosTheta + right * (sinTheta * math.cos(phi)) + forward * (sinTheta * math.sin(phi))).Unit
end

-- A count x scale, at least 1 when the base emits (FXController/Quality.scaleCount's rule).
function ShotVfx.scaleCount(base: number, scale: number): number
	if base ~= base or scale ~= scale or base <= 0 or scale <= 0 then
		return 0
	end
	return math.max(1, math.floor(base * scale + 0.5))
end

local function colorKey(color: Color3): string
	return string.format(
		"%d_%d_%d",
		math.floor(color.R * 255 + 0.5),
		math.floor(color.G * 255 + 0.5),
		math.floor(color.B * 255 + 0.5)
	)
end

-- A frame at `position` whose +Y is `up`.
local function orientedAt(position: Vector3, up: Vector3): CFrame
	local axis = if up.Magnitude > 1e-6 then up.Unit else Vector3.yAxis
	local reference = if math.abs(axis.Y) < 0.95 then Vector3.yAxis else Vector3.xAxis
	local right = axis:Cross(reference).Unit
	return CFrame.fromMatrix(position, right, axis)
end

local function finite(v: Vector3): boolean
	return v.X == v.X and v.Y == v.Y and v.Z == v.Z and math.abs(v.X) < 1e9 and math.abs(v.Y) < 1e9 and math.abs(v.Z) < 1e9
end

local function pick(rng: Random, range: { number }): number
	return range[1] + (range[2] - range[1]) * rng:NextNumber()
end

local function configurePart(part: BasePart)
	part.Anchored = true
	part.CanCollide = false
	part.CanQuery = false
	part.CanTouch = false
	part.CastShadow = false
	part.Material = Enum.Material.SmoothPlastic
	part.Reflectance = CFG.Head.Reflectance
	part.Size = Vector3.one
	part.CFrame = HIDDEN
end

------------------------------------------------------------------------------------------------
-- The object
------------------------------------------------------------------------------------------------

type Self = {
	_options: Options,
	_rng: Random,
	_anchor: BasePart,
	_banks: { [string]: Bank },
	_bankCount: number,
	_uses: number,
	_bits: { Bit }, -- live drips and globs
	_bitPool: { Bit },
	_drips: number,
	_blobs: number,
	_retiring: { Retiring },
	_beams: { BeamFx },
	_frame: number,
	_impactsThisFrame: number,
	_tierName: string,
	_tier: TierSpec,
	_textureOk: { [string]: boolean },
	_colors: { [string]: ColorSequence },
	_colorCount: number,
	_timeScale: number,
	_stats: { Impacts: number, Lite: number, Culled: number, Emitted: number, DripsSpawned: number, BlobsSpawned: number },
	_destroyed: boolean,
	_muzzlesThisFrame: number,
	_carriers: { [string]: Carrier },
	_dropped: { Carrier },
	_carrierPool: { BasePart },
	_orbs: { [string]: Orb },
	_orbPool: { Orb },
	_clock: number, -- seconds of Step time (orb specks)
	_fields: { [string]: Field }, -- (teleport) areas of rising ink showing
	_fading: { Field }, -- ... stopped, fading out
	_fieldPool: { Field },
}

local Methods = {}
Methods.__index = Methods

local function tierSpec(name: string): (string, TierSpec)
	local spec = (CFG.Quality :: any)[name]
	if spec == nil then
		return "Medium", CFG.Quality.Medium
	end
	return name, spec
end

function ShotVfx.new(options: Options): ShotVfx
	if type(options) ~= "table" or typeof(options.Parent) ~= "Instance" then
		error("ShotVfx.new: options.Parent (Instance) is required", 2)
	end
	local anchor = Instance.new("Part")
	anchor.Name = "ShotVfxAnchor"
	configurePart(anchor)
	anchor.Transparency = 1
	anchor.CFrame = CFrame.identity
	anchor.Parent = options.Parent
	local tierName, tier = tierSpec(options.Tier or "Medium")
	local self: Self = {
		_options = options,
		_rng = options.Random or Random.new(),
		_anchor = anchor,
		_banks = {},
		_bankCount = 0,
		_uses = 0,
		_bits = {},
		_bitPool = {},
		_drips = 0,
		_blobs = 0,
		_retiring = {},
		_beams = {},
		_frame = 0,
		_impactsThisFrame = 0,
		_tierName = tierName,
		_tier = tier,
		_textureOk = {},
		_colors = {},
		_colorCount = 0,
		_timeScale = 1,
		_stats = { Impacts = 0, Lite = 0, Culled = 0, Emitted = 0, DripsSpawned = 0, BlobsSpawned = 0 },
		_destroyed = false,
		_muzzlesThisFrame = 0,
		_carriers = {},
		_dropped = {},
		_carrierPool = {},
		_orbs = {},
		_orbPool = {},
		_clock = 0,
		_fields = {},
		_fading = {},
		_fieldPool = {},
	}
	local object = setmetatable(self :: any, Methods)
	if options.Preload ~= false then
		-- (2026-10-08) preload through emitters, the way the textures are drawn: a content-id STRING preload
		-- reported Failure for freshly uploaded images that emitters load and draw fine (seen in Studio)
		local probes: { Instance } = {}
		for texture in FALLBACKS do
			local probe = Instance.new("ParticleEmitter")
			probe.Enabled = false
			probe.Texture = texture
			table.insert(probes, probe)
		end
		task.spawn(function()
			pcall(function()
				ContentProvider:PreloadAsync(probes, function(contentId: string, status: Enum.AssetFetchStatus)
					if not self._destroyed and FALLBACKS[contentId] ~= nil then
						object:SetTextureOk(contentId, status == Enum.AssetFetchStatus.Success)
					end
				end)
			end)
			for _, probe in probes do
				probe:Destroy()
			end
		end)
	end
	return object :: ShotVfx
end

-- The look an emitter spec gets with the texture's current status: the pack's art unless its texture is
-- known to fail (user, 2026-10-08: the still fallback must not show while a load is merely unconfirmed).
local function textureLook(self: Self, spec: EmitterSpec): FallbackSpec?
	local fallback = FALLBACKS[spec.Texture]
	if fallback ~= nil and self._textureOk[spec.Texture] == false then
		return fallback
	end
	return nil
end

local function applyLook(self: Self, emitter: ParticleEmitter, spec: EmitterSpec, scale: number)
	local fallback = textureLook(self, spec)
	emitter.Texture = if fallback ~= nil then fallback.Texture else spec.Texture
	emitter.Size = ShotVfx.sequence(spec.Size, scale * (if fallback ~= nil and fallback.SizeScale then fallback.SizeScale else 1))
	emitter.Transparency = ShotVfx.sequence(if fallback ~= nil and fallback.Transparency then fallback.Transparency else spec.Transparency)
	emitter.Brightness = (if fallback ~= nil and fallback.Brightness then fallback.Brightness else spec.Brightness) * PAINT.Scale
	local flipbook = spec.Flipbook
	if flipbook ~= nil and fallback == nil then
		emitter.FlipbookLayout = (Enum.ParticleFlipbookLayout :: any)[flipbook.Layout]
		emitter.FlipbookMode = (Enum.ParticleFlipbookMode :: any)[flipbook.Mode]
		emitter.FlipbookFramerate = NumberRange.new(flipbook.Framerate)
		emitter.FlipbookStartRandom = false
	else
		emitter.FlipbookLayout = Enum.ParticleFlipbookLayout.None
	end
end

local function buildEmitter(self: Self, name: string, spec: EmitterSpec, color: Color3, scale: number): ParticleEmitter
	local emitter = Instance.new("ParticleEmitter")
	emitter.Name = name
	emitter.Enabled = false
	emitter.Rate = 0
	emitter.LockedToPart = false
	emitter.Squash = if spec.Squash then ShotVfx.sequence(spec.Squash) else NumberSequence.new(0)
	emitter.Lifetime = NumberRange.new(spec.Lifetime[1], spec.Lifetime[2])
	-- sprays keep their shape at any size: speed and acceleration grow with it (drag is a rate)
	local spray = if spec.SpeedScales then scale else 1
	emitter.Speed = NumberRange.new(spec.Speed[1] * spray, spec.Speed[2] * spray)
	emitter.Acceleration = spec.Acceleration * spray
	emitter.SpreadAngle = Vector2.new(spec.SpreadAngle[1], spec.SpreadAngle[2])
	emitter.Rotation = NumberRange.new(spec.Rotation[1], spec.Rotation[2])
	emitter.RotSpeed = NumberRange.new(spec.RotSpeed[1], spec.RotSpeed[2])
	emitter.Drag = spec.Drag
	emitter.LightEmission = spec.LightEmission
	emitter.LightInfluence = spec.LightInfluence
	emitter.ZOffset = spec.ZOffset * math.min(scale, 1)
	emitter.EmissionDirection = (Enum.NormalId :: any)[spec.EmissionDirection]
	emitter.Orientation = (Enum.ParticleOrientation :: any)[spec.Orientation]
	local tint = ShotVfx.paintTint(color)
	if spec.Sheen ~= nil then
		tint = tint:Lerp(WHITE, spec.Sheen) -- (squid) a pale highlight on the ink
	end
	emitter.Color = ShotVfx.inkSequence(tint, CFG.ParticleColor)
	emitter.TimeScale = self._timeScale
	applyLook(self, emitter, spec, scale)
	return emitter
end

local function evictOldestBank(self: Self)
	local oldestKey: string? = nil
	local oldest = math.huge
	for key, bank in self._banks do
		if bank.LastUsed < oldest then
			oldest = bank.LastUsed
			oldestKey = key
		end
	end
	if oldestKey ~= nil then
		local bank = self._banks[oldestKey]
		self._banks[oldestKey] = nil
		self._bankCount -= 1
		for _, slot in bank.Slots do
			slot.Attachment:Destroy()
		end
	end
end

local function bankFor(self: Self, color: Color3, bucket: number, scale: number): Bank
	local key = colorKey(color) .. "@" .. bucket
	local bank = self._banks[key]
	if bank == nil then
		while self._bankCount >= math.max(1, self._tier.MaxBanks) do
			evictOldestBank(self)
		end
		bank = { Key = key, Color = color, Scale = scale, Slots = {}, LastUsed = 0 }
		self._banks[key] = bank
		self._bankCount += 1
	end
	local found = bank :: Bank
	self._uses += 1
	found.LastUsed = self._uses
	return found
end

-- A slot of `bank` that has not emitted this frame (a new one up to MAX_SLOTS, else the least recent).
local function slotFor(self: Self, bank: Bank): Slot
	local oldest: Slot? = nil
	for _, slot in bank.Slots do
		if slot.Frame < self._frame then
			slot.Frame = self._frame
			return slot
		end
		if oldest == nil or slot.Frame < (oldest :: Slot).Frame then
			oldest = slot
		end
	end
	if #bank.Slots >= MAX_SLOTS and oldest ~= nil then
		return oldest :: Slot
	end
	local attachment = Instance.new("Attachment")
	attachment.Name = "Bank_" .. bank.Key .. "_" .. (#bank.Slots + 1)
	attachment.Parent = self._anchor
	local created: Slot = { Attachment = attachment, Emitters = {}, Frame = self._frame }
	table.insert(bank.Slots, created)
	return created
end

local function emit(self: Self, bank: Bank, slot: Slot, name: string, countScale: number): number
	local spec = EMITTERS[name]
	if spec == nil then
		return 0
	end
	local emitter = slot.Emitters[name]
	if emitter == nil then
		local created = buildEmitter(self, name, spec, bank.Color, bank.Scale)
		created.Parent = slot.Attachment
		slot.Emitters[name] = created
		emitter = created
	end
	local count = ShotVfx.scaleCount(spec.EmitCount, countScale)
	if count > 0 then
		(emitter :: ParticleEmitter):Emit(count)
		self._stats.Emitted += count
	end
	return count
end

local function inkTrailColors(self: Self, color: Color3): ColorSequence
	local key = colorKey(color)
	local cached = self._colors[key]
	if cached ~= nil then
		return cached
	end
	if self._colorCount >= MAX_COLOR_CACHE then
		table.clear(self._colors)
		self._colorCount = 0
	end
	local created = ShotVfx.inkSequence(ShotVfx.paintTint(color), TRAIL.Color)
	self._colors[key] = created
	self._colorCount += 1
	return created
end

local function cameraDistance(self: Self, position: Vector3): number
	local camera = self._options.Camera
	if camera == nil then
		return 0
	end
	local ok, at = pcall(camera)
	if not ok or typeof(at) ~= "Vector3" then
		return 0
	end
	return (at - position).Magnitude
end

------------------------------------------------------------------------------------------------
-- Rounds: trail + head
------------------------------------------------------------------------------------------------

function Methods.DecorateRound(self: Self, part: BasePart)
	if part:FindFirstChild(TRAIL_NAME) ~= nil then
		return
	end
	local a = Instance.new("Attachment")
	a.Name = "TrailA"
	a.Parent = part
	local b = Instance.new("Attachment")
	b.Name = "TrailB"
	b.Parent = part
	local trail = Instance.new("Trail")
	trail.Name = TRAIL_NAME
	trail.Attachment0 = a
	trail.Attachment1 = b
	trail.Enabled = false
	trail.FaceCamera = true
	trail.Texture = ""
	trail.TextureMode = Enum.TextureMode.Stretch
	trail.TextureLength = 1
	trail.MinLength = TRAIL.MinLength
	trail.MaxLength = 0
	trail.Lifetime = TRAIL.Lifetime
	trail.Brightness = TRAIL.Brightness * PAINT.Scale
	trail.LightEmission = TRAIL.LightEmission
	trail.LightInfluence = TRAIL.LightInfluence
	trail.Transparency = ShotVfx.sequence(TRAIL.Transparency)
	trail.WidthScale = ShotVfx.sequence(TRAIL.WidthScale)
	trail.Parent = part
end

-- The trail's width for a round of `radius` (hit radius, studs).
function ShotVfx.trailWidth(radius: number): number
	if type(radius) ~= "number" or radius ~= radius then
		return TRAIL.MinWidth
	end
	return math.clamp(radius * TRAIL.WidthPerRadius, TRAIL.MinWidth, TRAIL.MaxWidth)
end

function Methods.PrepareRound(self: Self, part: BasePart, radius: number, color: Color3)
	local trail = part:FindFirstChild(TRAIL_NAME) :: Trail?
	part.Transparency = 0
	if trail == nil then
		return
	end
	local width = ShotVfx.trailWidth(radius)
	local a = trail.Attachment0
	local b = trail.Attachment1
	if a ~= nil and b ~= nil then
		a.Position = Vector3.new(width / 2, 0, 0)
		b.Position = Vector3.new(-width / 2, 0, 0)
	end
	trail.Enabled = false
	trail.Lifetime = TRAIL.Lifetime
	trail.Color = inkTrailColors(self, color)
	trail:Clear()
end

function Methods.StartTrail(self: Self, part: BasePart, cframe: CFrame)
	local trail = part:FindFirstChild(TRAIL_NAME) :: Trail?
	part.CFrame = cframe
	if trail ~= nil then
		trail:Clear()
		trail.Enabled = true
	end
end

local function release(self: Self, part: BasePart)
	part.CFrame = HIDDEN
	part.Transparency = 0
	local releaseRound = self._options.ReleaseRound
	if releaseRound ~= nil then
		releaseRound(part)
	end
end

function Methods.RetireRound(self: Self, part: BasePart, finish: Vector3?)
	local trail = part:FindFirstChild(TRAIL_NAME) :: Trail?
	if trail == nil or not trail.Enabled then
		if trail ~= nil then
			trail:Clear()
		end
		release(self, part)
		return
	end
	part.Transparency = 1 -- the head is gone; the trail draws one more frame to where the round ended
	if finish ~= nil and finite(finish) then
		part.CFrame = CFrame.new(finish)
	end
	table.insert(self._retiring, { Part = part, Trail = trail, Frame = self._frame, Age = 0, Hold = trail.Lifetime + 0.05 })
end

------------------------------------------------------------------------------------------------
-- Drips and globs (pooled ink-mesh bits)
------------------------------------------------------------------------------------------------

local function takeBit(self: Self, color: Color3, glob: boolean): Bit
	local bit = table.remove(self._bitPool)
	if bit == nil or bit.Part.Parent == nil then
		local part = Instance.new("Part")
		part.Name = "InkBit"
		configurePart(part)
		local mesh = Instance.new("SpecialMesh")
		mesh.MeshType = Enum.MeshType.Sphere
		mesh.Parent = part
		part.Parent = self._options.Parent
		bit = {
			Part = part,
			Mesh = mesh,
			Glob = false,
			Position = Vector3.zero,
			Velocity = Vector3.zero,
			Age = 0,
			Life = 1,
			Size = Vector3.one,
			Gravity = 0,
			Shrink = 0.4,
		}
	end
	local taken = bit :: Bit
	taken.Glob = glob
	taken.Part.Color = color
	taken.Part.Transparency = 0
	taken.FloorY = nil
	taken.PlaneOrigin = nil
	taken.PlaneNormal = nil
	taken.Age = 0
	return taken
end

local function dropBit(self: Self, index: number)
	local bit = self._bits[index]
	local last = #self._bits
	self._bits[index] = self._bits[last]
	self._bits[last] = nil
	if bit.Glob then
		self._blobs = math.max(0, self._blobs - 1)
	else
		self._drips = math.max(0, self._drips - 1)
	end
	bit.Part.CFrame = HIDDEN
	if #self._bitPool < MAX_POOLED_BITS then
		table.insert(self._bitPool, bit)
	else
		bit.Part:Destroy()
	end
end

-- The oldest live bit of a kind makes room.
local function makeRoom(self: Self, glob: boolean)
	local oldest: number? = nil
	for index, bit in self._bits do
		if bit.Glob == glob and (oldest == nil or bit.Age > self._bits[oldest :: number].Age) then
			oldest = index
		end
	end
	if oldest ~= nil then
		dropBit(self, oldest)
	end
end

-- `style` (ShotVfxConfig.DripStyles) changes the drip's size, fall and life (nil = a round's drip).
function Methods.Drip(self: Self, position: Vector3, velocity: Vector3, color: Color3, width: number, style: string?): boolean
	if self._destroyed or not self._tier.Drips or not finite(position) or not finite(velocity) then
		return false
	end
	if cameraDistance(self, position) > self._tier.DripDistance then
		return false
	end
	if self._drips >= DRIP.MaxLive then
		makeRoom(self, false)
	end
	local look = (if style ~= nil then DRIP_STYLES[style] else nil) or DRIP
	local rng = self._rng
	local bit = takeBit(self, color, false)
	local size = pick(rng, look.Size) * math.max(width, 0.2)
	bit.Size = Vector3.new(size, size, size * look.Stretch)
	bit.Position = position
	bit.Velocity = velocity * look.Carry
		+ Vector3.new((rng:NextNumber() * 2 - 1) * look.Jitter, -pick(rng, look.Drop), (rng:NextNumber() * 2 - 1) * look.Jitter)
	bit.Life = pick(rng, look.Life)
	bit.Gravity = look.Gravity
	bit.Shrink = look.Shrink
	local ground = self._options.Ground
	if ground ~= nil then
		local ok, hit = pcall(ground, position, Vector3.new(0, -DRIP.Probe, 0))
		if ok and typeof(hit) == "Vector3" then
			bit.FloorY = hit.Y
		end
	end
	table.insert(self._bits, bit)
	self._drips += 1
	self._stats.DripsSpawned += 1
	return true
end

type GlobLook = { Size: { number }?, Speed: { number }?, Spread: number?, Life: { number }? }

local function spawnBlob(self: Self, origin: Vector3, axis: Vector3, color: Color3, scale: number, plane: Vector3?, look: GlobLook?): Bit
	if self._blobs >= BLOB.MaxLive then
		makeRoom(self, true)
	end
	local rng = self._rng
	local bit = takeBit(self, color, true)
	local size = pick(rng, (look and look.Size) or BLOB.Size) * scale
	bit.Size = Vector3.new(size, size, size * BLOB.Stretch)
	local direction = ShotVfx.coneDirection(axis, (look and look.Spread) or BLOB.Spread, rng:NextNumber(), rng:NextNumber())
	bit.Position = origin
	bit.Velocity = direction * pick(rng, (look and look.Speed) or BLOB.Speed) * math.sqrt(scale)
	bit.Life = pick(rng, (look and look.Life) or BLOB.Life)
	bit.Gravity = BLOB.Gravity
	bit.Shrink = BLOB.Shrink
	bit.PlaneOrigin = origin
	bit.PlaneNormal = plane
	table.insert(self._bits, bit)
	self._blobs += 1
	self._stats.BlobsSpawned += 1
	return bit
end

------------------------------------------------------------------------------------------------
-- Impacts
------------------------------------------------------------------------------------------------

function Methods.Impact(self: Self, position: Vector3, normal: Vector3, color: Color3, size: number, body: boolean?): boolean
	if self._destroyed or not finite(position) then
		return false
	end
	local tier = self._tier
	if cameraDistance(self, position) > tier.MaxDistance then
		self._stats.Culled += 1
		return false
	end
	local up = if finite(normal) and normal.Magnitude > 1e-3 then normal.Unit else Vector3.yAxis
	local scale = ShotVfx.scaleFor(size)
	local bucket, bucketScale = ShotVfx.bucketFor(scale)
	local big = type(size) == "number" and size >= IMPACT.BigSize
	local countScale = tier.CountScale * (if big then IMPACT.Big.CountScale else 1)
	local lite = self._impactsThisFrame >= tier.MaxImpactsPerFrame
	self._impactsThisFrame += 1
	local bank = bankFor(self, color, bucket, bucketScale)
	local slot = slotFor(self, bank)
	slot.Attachment.WorldCFrame = orientedAt(position + up * IMPACT.Lift, up)
	local isBody = body == true
	if lite then
		self._stats.Lite += 1
		emit(self, bank, slot, if isBody then "BurstSplat" else "SplatFlat", 1)
		return true
	end
	local set = if isBody then tier.BodyBurst else CFG.Sets.Surface
	for _, name in set do
		emit(self, bank, slot, name, countScale)
	end
	if big and not isBody then
		-- (all guns and utilities) a bomb / special / rocket splat also bursts: swirl, specks, sparks
		for _, name in CFG.Sets.Big do
			emit(self, bank, slot, name, countScale)
		end
	end
	local blobs = math.floor(tier.Blobs * (if big then IMPACT.Big.BlobScale else 1) + 0.5)
	if blobs > 0 then
		-- a body hit throws its globs back toward the shooter (up = -travel) and a little upward
		local axis = if isBody then (up * BLOB.BodyBack + Vector3.yAxis * (1 - BLOB.BodyBack)) else up
		local plane = if isBody then nil else up -- body globs just fall (no floor known)
		for _ = 1, blobs do
			spawnBlob(self, position + up * IMPACT.Lift, axis, color, scale, plane)
		end
	end
	self._stats.Impacts += 1
	return true
end

------------------------------------------------------------------------------------------------
-- Charger ribbons
------------------------------------------------------------------------------------------------

local function beamTransparency(fade: number): NumberSequence
	-- the trail's transparency along the ribbon (head at the target = time 0), faded as a whole by `fade`
	local keypoints = {}
	for _, point in TRAIL.Transparency do
		local base = point[2]
		table.insert(keypoints, NumberSequenceKeypoint.new(point[1], 1 - (1 - base) * (1 - fade)))
	end
	return NumberSequence.new(keypoints)
end

function Methods.Beam(self: Self, from: Vector3, to: Vector3, color: Color3, width: number)
	if self._destroyed or not finite(from) or not finite(to) then
		return
	end
	local entry: BeamFx? = nil
	for _, beam in self._beams do
		if not beam.Live then
			entry = beam
			break
		end
	end
	if entry == nil then
		if #self._beams >= BEAM.MaxLive then
			-- the oldest live ribbon makes room
			local oldest: BeamFx? = nil
			for _, beam in self._beams do
				if oldest == nil or beam.Age > (oldest :: BeamFx).Age then
					oldest = beam
				end
			end
			entry = oldest
		else
			local head = Instance.new("Attachment")
			head.Name = "BeamHead"
			head.Parent = self._anchor
			local tail = Instance.new("Attachment")
			tail.Name = "BeamTail"
			tail.Parent = self._anchor
			local beam = Instance.new("Beam")
			beam.Name = "InkBeam"
			beam.Attachment0 = head
			beam.Attachment1 = tail
			beam.FaceCamera = true
			beam.Segments = 1
			beam.Texture = ""
			beam.Brightness = BEAM.Brightness * PAINT.Scale
			beam.LightEmission = BEAM.LightEmission
			beam.LightInfluence = BEAM.LightInfluence
			beam.Enabled = false
			beam.Parent = self._anchor
			local created: BeamFx = { Head = head, Tail = tail, Beam = beam, Age = 0, Duration = BEAM.Duration, Width = 0.1, Live = false }
			table.insert(self._beams, created)
			entry = created
		end
	end
	local fx = entry :: BeamFx
	local w = math.max(width, 0.05) * BEAM.WidthScale
	fx.Head.WorldPosition = to
	fx.Tail.WorldPosition = from
	fx.Width = w
	fx.Age = 0
	fx.Duration = BEAM.Duration
	fx.Live = true
	fx.Beam.Color = inkTrailColors(self, color)
	fx.Beam.Width0 = w
	fx.Beam.Width1 = w * BEAM.TailWidth
	fx.Beam.Transparency = beamTransparency(0)
	fx.Beam.Enabled = true
	-- ink falling off the shot along its length
	local length = (to - from).Magnitude
	if length > BEAM.DripEvery then
		local count = math.min(BEAM.MaxDrips, math.floor(length / BEAM.DripEvery))
		local direction = (to - from) / length
		for index = 1, count do
			local along = (index - 0.5 + (self._rng:NextNumber() - 0.5) * 0.6) / count
			Methods.Drip(self, from:Lerp(to, along), direction * 20, color, w)
		end
	end
end

------------------------------------------------------------------------------------------------
-- (all guns and utilities) muzzle splashes, charge orbs, carried trails, slam rings
------------------------------------------------------------------------------------------------

-- The muzzle splash of one shot of `rounds` rounds leaving `position` along `direction`.
function Methods.Muzzle(self: Self, position: Vector3, direction: Vector3, color: Color3, rounds: number?, scale: number?): boolean
	if self._destroyed or not finite(position) or not finite(direction) or direction.Magnitude < 1e-3 then
		return false
	end
	local tier = self._tier
	if cameraDistance(self, position) > tier.MaxDistance then
		return false
	end
	local extra = math.max(0, math.floor((rounds or 1) + 0.5) - 1)
	local size = scale or math.min(MUZZLE.Scale + extra * MUZZLE.PerExtraRound, MUZZLE.MaxScale)
	local bucket, bucketScale = ShotVfx.bucketFor(size)
	local axis = direction.Unit
	local bank = bankFor(self, color, bucket, bucketScale)
	local slot = slotFor(self, bank)
	slot.Attachment.WorldCFrame = orientedAt(position, axis)
	local busy = self._muzzlesThisFrame >= tier.MaxImpactsPerFrame
	self._muzzlesThisFrame += 1
	for _, name in CFG.Sets.Muzzle do
		if not busy or name == "MuzzleSplat" then
			emit(self, bank, slot, name, tier.CountScale)
		end
	end
	if not busy and tier.Blobs > 0 and cameraDistance(self, position) <= tier.DripDistance then
		local globs = MUZZLE.Globs + math.floor(extra / 3)
		local look: GlobLook = { Size = MUZZLE.GlobSize, Speed = MUZZLE.GlobSpeed, Spread = MUZZLE.Spread }
		for _ = 1, globs do
			spawnBlob(self, position, axis, color, 1, nil, look)
		end
	end
	return true
end

-- An ink orb at `position` this frame (call every frame while it should show; it goes the frame after).
function Methods.Orb(self: Self, key: string, position: Vector3, size: number, color: Color3)
	if self._destroyed or not finite(position) then
		return
	end
	local orb = self._orbs[key]
	if orb == nil then
		local pooled = table.remove(self._orbPool)
		if pooled == nil or pooled.Part.Parent == nil then
			local part = Instance.new("Part")
			part.Name = "InkOrb"
			configurePart(part)
			local mesh = Instance.new("SpecialMesh")
			mesh.MeshType = Enum.MeshType.Sphere
			mesh.Parent = part
			part.Parent = self._options.Parent
			pooled = { Part = part, Mesh = mesh, Frame = 0, SpeckAt = 0, Phase = self._rng:NextNumber() * 6.28 }
		end
		orb = pooled :: Orb
		self._orbs[key] = orb :: Orb
	end
	local o = orb :: Orb
	o.Frame = self._frame
	o.Part.Color = color
	local wobble = 1 + ORB.Pulse * math.sin(self._clock * ORB.PulseRate + o.Phase)
	local d = math.clamp(size, ORB.MinSize, ORB.MaxSize) * wobble
	o.Mesh.Scale = Vector3.new(d, d, d)
	o.Part.CFrame = CFrame.new(position)
	-- a growing orb throws off a little ink now and then
	if self._clock >= o.SpeckAt and self._blobs < BLOB.MaxLive and cameraDistance(self, position) <= self._tier.DripDistance then
		o.SpeckAt = self._clock + ORB.SpeckEvery
		spawnBlob(self, position, Vector3.yAxis, color, 1, nil, { Size = { d * 0.18, d * 0.3 }, Speed = { 3, 7 }, Spread = 120, Life = { 0.25, 0.4 } })
	end
end

local function trailPreset(preset: string): { Width: number, Lifetime: number }
	return (CFG.Trails :: any)[preset] or CFG.Trails.Grenade
end

-- An ink trail following `key` (a grenade, rocket, canister) at `position` this frame, in the preset's width.
function Methods.Carry(self: Self, key: string, position: Vector3, color: Color3, preset: string)
	if self._destroyed or not finite(position) then
		return
	end
	local carrier = self._carriers[key]
	if carrier == nil then
		local part = table.remove(self._carrierPool)
		if part == nil or part.Parent == nil then
			local created = Instance.new("Part")
			created.Name = "InkTrailCarrier"
			configurePart(created)
			created.Transparency = 1
			created.Parent = self._options.Parent
			Methods.DecorateRound(self, created)
			part = created
		end
		local p = part :: BasePart
		local trail = p:FindFirstChild(TRAIL_NAME) :: Trail
		local look = trailPreset(preset)
		local a, b = trail.Attachment0, trail.Attachment1
		if a ~= nil and b ~= nil then
			a.Position = Vector3.new(look.Width / 2, 0, 0)
			b.Position = Vector3.new(-look.Width / 2, 0, 0)
		end
		trail.Lifetime = look.Lifetime
		trail.Color = inkTrailColors(self, color)
		p.CFrame = CFrame.new(position)
		trail:Clear()
		trail.Enabled = true
		carrier = { Part = p, Trail = trail, Frame = self._frame, Age = 0, Hold = look.Lifetime + 0.05 }
		self._carriers[key] = carrier :: Carrier
	else
		carrier.Part.CFrame = CFrame.new(position)
	end
	(carrier :: Carrier).Frame = self._frame
end

-- The thing `key` stopped (exploded, landed, removed): its trail fades out where it was.
function Methods.Drop(self: Self, key: string)
	local carrier = self._carriers[key]
	if carrier == nil then
		return
	end
	self._carriers[key] = nil
	carrier.Trail.Enabled = false
	carrier.Age = 0
	table.insert(self._dropped, carrier)
end

-- A ring of ink-mesh globs bursting out along the ground from `center` (Tidal Slam).
function Methods.Ring(self: Self, center: Vector3, radius: number, color: Color3): boolean
	if self._destroyed or not finite(center) or cameraDistance(self, center) > self._tier.MaxDistance then
		return false
	end
	local rng = self._rng
	local count = math.max(4, math.floor(RING.Count * self._tier.CountScale + 0.5))
	for index = 1, count do
		local angle = (index - 1 + rng:NextNumber() * 0.6) / count * math.pi * 2
		local out = Vector3.new(math.cos(angle), 0, math.sin(angle))
		local bit = spawnBlob(self, center + out * math.min(radius * 0.15, 3) + Vector3.new(0, 0.4, 0), out, color, 1, nil, {
			Size = RING.Size,
			Speed = { 1, 1 },
			Spread = 0,
			Life = RING.Life,
		})
		bit.Velocity = out * pick(rng, RING.Speed) + Vector3.new(0, pick(rng, RING.Up), 0)
		bit.FloorY = center.Y - 0.3
	end
	return true
end

------------------------------------------------------------------------------------------------
-- (teleport, 2026-10-09) sets played anywhere, areas of rising ink (Super Jump)
------------------------------------------------------------------------------------------------

-- One ShotVfxConfig.Sets set at `position`, its emitters' +Y along `direction`, in the bank size nearest `scale`
-- (default 1). `range`: studs from the camera it still plays within (default: the tier's MaxDistance).
function Methods.PlaySet(self: Self, position: Vector3, direction: Vector3, color: Color3, set: string, scale: number?, range: number?): boolean
	local names = (CFG.Sets :: any)[set]
	if self._destroyed or names == nil or not finite(position) then
		return false
	end
	if cameraDistance(self, position) > (range or self._tier.MaxDistance) then
		return false
	end
	local up = if finite(direction) and direction.Magnitude > 1e-3 then direction.Unit else Vector3.yAxis
	local bucket, bucketScale = ShotVfx.bucketFor(scale or 1)
	local bank = bankFor(self, color, bucket, bucketScale)
	local slot = slotFor(self, bank)
	slot.Attachment.WorldCFrame = orientedAt(position, up)
	for _, name in names do
		emit(self, bank, slot, name, self._tier.CountScale)
	end
	return true
end

local function fieldPreset(preset: string): any
	return FIELDS[preset] or FIELDS.JumpMarker
end

-- `points` (time, transparency) faded as a whole by `fade` (0 = as authored, 1 = gone).
local function fadedSequence(points: Points, fade: number): NumberSequence
	local keypoints = {}
	for _, point in points do
		table.insert(keypoints, NumberSequenceKeypoint.new(point[1], 1 - (1 - point[2]) * (1 - fade)))
	end
	return NumberSequence.new(keypoints)
end

local function takeField(self: Self, preset: string): Field
	for index, pooled in self._fieldPool do
		if pooled.Preset == preset and pooled.Part.Parent ~= nil then
			table.remove(self._fieldPool, index)
			pooled.Age = 0
			pooled.Color = nil
			pooled.Radius = -1
			return pooled
		end
	end
	local look = fieldPreset(preset)
	local part = Instance.new("Part")
	part.Name = "InkField"
	configurePart(part)
	part.Transparency = 1
	local points: { Attachment } = {}
	local emitters: { ParticleEmitter } = {}
	local rates: { number } = {}
	local hold = look.Column.FadeTime
	for index = 0, look.Points do
		local point = Instance.new("Attachment")
		point.Name = "FieldPoint" .. index
		point.Parent = part
		table.insert(points, point)
		for _, entry in look.Emitters do
			local spec = EMITTERS[entry.Name]
			if spec ~= nil then
				local emitter = buildEmitter(self, entry.Name, spec, WHITE, look.Scale)
				emitter.Parent = point
				table.insert(emitters, emitter)
				table.insert(rates, entry.Rate)
				hold = math.max(hold, spec.Lifetime[2])
			end
		end
	end
	local base = Instance.new("Attachment")
	base.Name = "ColumnBase"
	base.Parent = part
	local top = Instance.new("Attachment")
	top.Name = "ColumnTop"
	top.Position = Vector3.new(0, look.Column.Height, 0)
	top.Parent = part
	local beams: { Beam } = {}
	for _, beamLook in look.Column.Beams do
		local beam = Instance.new("Beam")
		beam.Name = "InkColumn"
		beam.Attachment0 = base
		beam.Attachment1 = top
		beam.FaceCamera = true
		beam.Segments = 1
		beam.Texture = ""
		beam.Brightness = look.Column.Brightness * PAINT.Scale
		beam.LightEmission = look.Column.LightEmission
		beam.LightInfluence = look.Column.LightInfluence
		beam.Width0 = beamLook.Width[1]
		beam.Width1 = beamLook.Width[2]
		beam.Transparency = ShotVfx.sequence(beamLook.Transparency)
		beam.Enabled = false
		beam.Parent = part
		table.insert(beams, beam)
	end
	part.Parent = self._options.Parent
	return {
		Part = part,
		Preset = preset,
		Points = points,
		Emitters = emitters,
		Rates = rates,
		Base = base,
		Top = top,
		Beams = beams,
		Color = nil,
		Radius = -1,
		Frame = 0,
		Phase = self._rng:NextNumber() * 6.28,
		Age = 0,
		Hold = hold + 0.05,
	}
end

local function stopField(field: Field)
	for _, emitter in field.Emitters do
		emitter.Enabled = false
	end
end

local function poolField(self: Self, field: Field)
	stopField(field)
	for _, beam in field.Beams do
		beam.Enabled = false
	end
	field.Part.CFrame = HIDDEN
	if #self._fieldPool < 8 then
		table.insert(self._fieldPool, field)
	else
		field.Part:Destroy()
	end
end

-- The column breathes a little.
local function breatheField(self: Self, field: Field)
	local column = fieldPreset(field.Preset).Column
	local wobble = 1 + column.Pulse * math.sin(self._clock * column.PulseRate + field.Phase)
	for index, beam in field.Beams do
		local width = column.Beams[index].Width
		beam.Width0 = width[1] * wobble
		beam.Width1 = width[2] * wobble
	end
end

-- An area of rising ink at `position` (`radius` studs) this frame: call every frame while it shows (it stops the
-- frame after: its column fades and its particles finish). preset = ShotVfxConfig.Fields.
function Methods.Field(self: Self, key: string, position: Vector3, radius: number, color: Color3, preset: string)
	if self._destroyed or not finite(position) or type(radius) ~= "number" or radius ~= radius then
		return
	end
	local look = fieldPreset(preset)
	local field = self._fields[key]
	local start = false
	if field == nil then
		-- a field of this look and ink still fading out (a marker between two phases) comes back as it is
		for index, fading in self._fading do
			if fading.Preset == preset and fading.Color == color then -- (Color applies to its live particles)
				local last = #self._fading
				self._fading[index] = self._fading[last]
				self._fading[last] = nil
				field = fading
				break
			end
		end
		if field == nil then
			field = takeField(self, preset)
		end
		self._fields[key] = field :: Field
		start = true
	end
	local f = field :: Field
	f.Frame = self._frame
	f.Part.CFrame = CFrame.new(position)
	if f.Color ~= color then
		f.Color = color
		local tint = ShotVfx.paintTint(color)
		local inkColors = ShotVfx.inkSequence(tint, CFG.ParticleColor)
		for _, emitter in f.Emitters do
			emitter.Color = inkColors
		end
		for index, beam in f.Beams do
			local white = look.Column.Beams[index].White
			beam.Color = ColorSequence.new(tint:Lerp(WHITE, white), tint:Lerp(WHITE, math.min(1, white + 0.25)))
		end
	end
	if math.abs(f.Radius - radius) > 0.01 then
		f.Radius = radius
		local ring = radius * look.RingAt
		local count = #f.Points - 1
		for index, point in f.Points do
			if index == 1 then
				point.Position = Vector3.zero
			else
				local angle = (index - 2) / count * math.pi * 2
				point.Position = Vector3.new(math.cos(angle) * ring, 0, math.sin(angle) * ring)
			end
		end
	end
	if start then
		f.Age = 0
		local countScale = self._tier.CountScale
		for index, emitter in f.Emitters do
			emitter.Rate = f.Rates[index] * countScale
			emitter.Enabled = true
		end
		for index, beam in f.Beams do
			beam.Transparency = ShotVfx.sequence(look.Column.Beams[index].Transparency)
			beam.Enabled = true
		end
	end
end

------------------------------------------------------------------------------------------------
-- (VFX audit, 2026-10-09) glob sprays for FXController's recipes (death bursts)
------------------------------------------------------------------------------------------------

-- `count` ink-mesh globs thrown from `position` in a cone around `direction`; `scale` sizes them (speed x sqrt).
-- (squid, 2026-10-08) `land`: `direction` is a surface's normal and each glob ends where it falls back through it.
function Methods.Globs(self: Self, position: Vector3, direction: Vector3, color: Color3, count: number, scale: number?, speed: { number }?, spread: number?, land: boolean?): number
	if self._destroyed or not finite(position) or type(count) ~= "number" or count ~= count then
		return 0
	end
	if cameraDistance(self, position) > self._tier.MaxDistance then
		return 0
	end
	local axis = if finite(direction) and direction.Magnitude > 1e-3 then direction.Unit else Vector3.yAxis
	local total = math.max(0, math.floor(count + 0.5))
	local look: GlobLook = { Speed = speed, Spread = spread }
	local plane = if land == true then axis else nil
	for _ = 1, total do
		spawnBlob(self, position, axis, color, scale or 1, plane, look)
	end
	return total
end

------------------------------------------------------------------------------------------------
-- Frame step
------------------------------------------------------------------------------------------------

function Methods.Step(self: Self, dt: number, parts: { BasePart }, cframes: { CFrame })
	if self._destroyed then
		return
	end
	self._frame += 1
	local step = math.clamp(dt, 0, 0.1) * self._timeScale
	self._clock += step
	-- carried trails: forgotten ones (no Carry for a while) are dropped; dropped ones fade, then pool
	for key, carrier in self._carriers do
		if self._frame - carrier.Frame > 30 then
			Methods.Drop(self, key)
		end
	end
	local dropIndex = 1
	while dropIndex <= #self._dropped do
		local carrier = self._dropped[dropIndex]
		carrier.Age += step
		if carrier.Age >= carrier.Hold then
			carrier.Trail:Clear()
			carrier.Part.CFrame = HIDDEN
			table.insert(self._carrierPool, carrier.Part)
			local last = #self._dropped
			self._dropped[dropIndex] = self._dropped[last]
			self._dropped[last] = nil
		else
			dropIndex += 1
		end
	end
	-- (teleport) fields not refreshed last frame stop emitting; their column fades, their particles finish, then
	-- the part pools
	for key, field in self._fields do
		if field.Frame < self._frame - 1 then
			self._fields[key] = nil
			stopField(field)
			table.insert(self._fading, field)
		else
			breatheField(self, field)
		end
	end
	local fadeIndex = 1
	while fadeIndex <= #self._fading do
		local field = self._fading[fadeIndex]
		field.Age += step
		local column = fieldPreset(field.Preset).Column
		local fade = math.clamp(field.Age / column.FadeTime, 0, 1)
		for index, beam in field.Beams do
			if fade >= 1 then
				beam.Enabled = false
			else
				beam.Transparency = fadedSequence(column.Beams[index].Transparency, fade)
			end
		end
		if field.Age >= field.Hold then
			local last = #self._fading
			self._fading[fadeIndex] = self._fading[last]
			self._fading[last] = nil
			poolField(self, field)
		else
			fadeIndex += 1
		end
	end
	-- orbs not refreshed last frame go
	for key, orb in self._orbs do
		if orb.Frame < self._frame - 1 then
			self._orbs[key] = nil
			orb.Part.CFrame = HIDDEN
			table.insert(self._orbPool, orb)
		end
	end
	-- rounds whose trails fade out (the frame after they retired the trail stops growing)
	local index = 1
	while index <= #self._retiring do
		local entry = self._retiring[index]
		entry.Age += step
		if self._frame >= entry.Frame + 2 and entry.Trail.Enabled then
			entry.Trail.Enabled = false
		end
		if entry.Age >= entry.Hold and not entry.Trail.Enabled then
			entry.Trail:Clear()
			local last = #self._retiring
			self._retiring[index] = self._retiring[last]
			self._retiring[last] = nil
			release(self, entry.Part)
		else
			index += 1
		end
	end
	-- drips and globs
	index = 1
	while index <= #self._bits do
		local bit = self._bits[index]
		bit.Age += step
		local velocity = bit.Velocity - Vector3.new(0, bit.Gravity * step, 0)
		local position = bit.Position + (bit.Velocity + velocity) * 0.5 * step
		bit.Velocity = velocity
		bit.Position = position
		local dead = bit.Age >= bit.Life
		if not dead and bit.FloorY ~= nil and position.Y <= (bit.FloorY :: number) then
			dead = true -- landed (the paint system draws the drop on the floor)
		end
		local planeOrigin = bit.PlaneOrigin
		local planeNormal = bit.PlaneNormal
		if not dead and planeOrigin ~= nil and planeNormal ~= nil and bit.Age > 0.05 then
			if (position - planeOrigin):Dot(planeNormal) < -0.05 then
				dead = true -- fell back into the surface it came out of
			end
		end
		if dead then
			dropBit(self, index)
		else
			local t = bit.Age / bit.Life
			local shrinkFrom = 1 - bit.Shrink
			local k = if t > shrinkFrom then math.max(0, 1 - (t - shrinkFrom) / bit.Shrink) else 1
			bit.Mesh.Scale = bit.Size * k
			table.insert(parts, bit.Part)
			table.insert(cframes, if velocity.Magnitude > 1e-3 then CFrame.lookAt(position, position + velocity) else CFrame.new(position))
			index += 1
		end
	end
	-- charger ribbons
	for _, fx in self._beams do
		if fx.Live then
			fx.Age += step
			local t = fx.Age / fx.Duration
			if t >= 1 then
				fx.Live = false
				fx.Beam.Enabled = false
			else
				fx.Beam.Transparency = beamTransparency(t * t)
				local w = fx.Width * (1 - BEAM.Thin * t)
				fx.Beam.Width0 = w
				fx.Beam.Width1 = w * BEAM.TailWidth
			end
		end
	end
	self._impactsThisFrame = 0
	self._muzzlesThisFrame = 0
end

------------------------------------------------------------------------------------------------
-- Settings, stats, teardown
------------------------------------------------------------------------------------------------

function Methods.SetTier(self: Self, tier: string)
	local name, spec = tierSpec(tier)
	if name == self._tierName then
		return
	end
	self._tierName = name
	self._tier = spec
	while self._bankCount > math.max(1, spec.MaxBanks) do
		evictOldestBank(self)
	end
end

function Methods.SetTextureOk(self: Self, texture: string, ok: boolean)
	if self._textureOk[texture] == ok then
		return
	end
	self._textureOk[texture] = ok
	for _, bank in self._banks do
		for _, slot in bank.Slots do
			for name, emitter in slot.Emitters do
				local spec = EMITTERS[name]
				if spec ~= nil and spec.Texture == texture then
					applyLook(self, emitter, spec, bank.Scale)
				end
			end
		end
	end
end

-- 0 freezes live particles and bits (screenshots), 1 = normal speed.
function Methods.SetTimeScale(self: Self, scale: number)
	self._timeScale = math.clamp(scale, 0, 1)
	for _, bank in self._banks do
		for _, slot in bank.Slots do
			for _, emitter in slot.Emitters do
				emitter.TimeScale = self._timeScale
			end
		end
	end
	for _, list in { self._fields, self._fading, self._fieldPool } :: { any } do
		for _, field in list do
			for _, emitter in (field :: Field).Emitters do
				emitter.TimeScale = self._timeScale
			end
		end
	end
end

function Methods.Clear(self: Self)
	for key in self._carriers do
		Methods.Drop(self, key)
	end
	for _, carrier in self._dropped do
		carrier.Trail.Enabled = false
		carrier.Trail:Clear()
		carrier.Part.CFrame = HIDDEN
		table.insert(self._carrierPool, carrier.Part)
	end
	table.clear(self._dropped)
	for key, orb in self._orbs do
		self._orbs[key] = nil
		orb.Part.CFrame = HIDDEN
		table.insert(self._orbPool, orb)
	end
	for key, field in self._fields do
		self._fields[key] = nil
		stopField(field)
		for _, emitter in field.Emitters do
			emitter:Clear()
		end
		poolField(self, field)
	end
	for index = #self._fading, 1, -1 do
		local field = self._fading[index]
		self._fading[index] = nil
		for _, emitter in field.Emitters do
			emitter:Clear()
		end
		poolField(self, field)
	end
	for _, entry in self._retiring do
		entry.Trail.Enabled = false
		entry.Trail:Clear()
		release(self, entry.Part)
	end
	table.clear(self._retiring)
	for index = #self._bits, 1, -1 do
		dropBit(self, index)
	end
	self._drips = 0
	self._blobs = 0
	for _, fx in self._beams do
		fx.Live = false
		fx.Beam.Enabled = false
	end
	for _, bank in self._banks do
		for _, slot in bank.Slots do
			for _, emitter in slot.Emitters do
				emitter:Clear()
			end
		end
	end
end

function Methods.GetStats(self: Self): Stats
	local emitters = 0
	local slots = 0
	for _, bank in self._banks do
		for _, slot in bank.Slots do
			slots += 1
			for _ in slot.Emitters do
				emitters += 1
			end
		end
	end
	local beams = 0
	for _, fx in self._beams do
		if fx.Live then
			beams += 1
		end
	end
	local fallbacks = {}
	for texture in FALLBACKS do
		if self._textureOk[texture] == false then
			table.insert(fallbacks, texture)
		end
	end
	table.sort(fallbacks)
	return {
		Tier = self._tierName,
		Impacts = self._stats.Impacts,
		Lite = self._stats.Lite,
		Culled = self._stats.Culled,
		Drips = self._drips,
		Blobs = self._blobs,
		Beams = beams,
		Retiring = #self._retiring,
		Banks = self._bankCount,
		Slots = slots,
		Emitters = emitters,
		Emitted = self._stats.Emitted,
		DripsSpawned = self._stats.DripsSpawned,
		BlobsSpawned = self._stats.BlobsSpawned,
		Fallbacks = fallbacks,
		Carried = (function(): number
			local n = 0
			for _ in self._carriers do
				n += 1
			end
			return n
		end)(),
		Orbs = (function(): number
			local n = 0
			for _ in self._orbs do
				n += 1
			end
			return n
		end)(),
		Fields = (function(): number
			local n = 0
			for _ in self._fields do
				n += 1
			end
			return n
		end)(),
	}
end

function Methods.Destroy(self: Self)
	if self._destroyed then
		return
	end
	Methods.Clear(self)
	self._destroyed = true
	for _, bit in self._bitPool do
		bit.Part:Destroy()
	end
	table.clear(self._bitPool)
	for _, part in self._carrierPool do
		part:Destroy()
	end
	table.clear(self._carrierPool)
	for _, orb in self._orbPool do
		orb.Part:Destroy()
	end
	table.clear(self._orbPool)
	for _, field in self._fieldPool do
		field.Part:Destroy()
	end
	table.clear(self._fieldPool)
	table.clear(self._banks)
	self._bankCount = 0
	table.clear(self._beams)
	self._anchor:Destroy()
end

ShotVfx._colorKey = colorKey
ShotVfx._orientedAt = orientedAt

return table.freeze(ShotVfx)
