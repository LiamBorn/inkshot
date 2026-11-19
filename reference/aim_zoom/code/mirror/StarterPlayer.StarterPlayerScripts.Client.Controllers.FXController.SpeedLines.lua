--!strict
--[[
	SpeedLines — the swim speed streaks (INKWAVE src/fx/screenfx.js "speed streaks", uSpeed):

	  * 96 angular lanes around the screen centre; about half of them carry a streak (a per-lane
	    hash, INKWAVE's step(0.5, h)), each with its own width, spacing and speed,
	  * the dashes fly outward at about two screen heights a second and fade in from 42 % of the
	    screen height out from the centre to 100 %, so they gather at the sides and in the corners,
	  * strength follows the local squid's speed while it swims in its ink: nothing below 6.5 m/s,
	    0.55 at the swim top speed, eased up at 5/s and down at 3/s, scaled by the CameraShake
	    setting (INKWAVE: settings.cameraShake), plus a short burst when the player turns into a squid,
	  * tinted with the local ink mixed 60 % toward white.

	The streaks are pooled ImageLabels (FXConfig.Screen.SpeedLines.Image, a soft tapered streak) in a
	full-bleed ScreenGui below the HUD that is disabled whenever idle, so walking costs nothing.
	Visual only. Driven by FXController (SetMotion / SetScale / Burst / Step).
	Owner: Chat 19.
]]

local ReplicatedStorage = game:GetService("ReplicatedStorage")

local FXConfig = require(ReplicatedStorage.Shared.Config.FXConfig)

local CFG = FXConfig.Screen.SpeedLines
local GUI_NAME = "InkFxSpeedLines"
local WHITE = Color3.new(1, 1, 1)
local TAU = math.pi * 2
local EPSILON = 1e-3
local MIN_THICKNESS = 1.5 -- px
local BURST_ATTACK = 0.06 -- seconds for the squid-form burst to reach its peak

export type Lane = {
	Cos: number,
	Sin: number,
	Degrees: number,
	K: number, -- dash periods per screen height along the lane (INKWAVE 1.2 + h)
	V: number, -- phase speed (INKWAVE 2.2 + 2.4 h); the dashes move outward at V / K heights a second
	C: number, -- phase offset (INKWAVE h * 10)
	HalfWidth: number, -- radians either side of the lane centre where the streak has faded out
}

export type Line = {
	X: number,
	Y: number,
	Length: number,
	Thickness: number,
	Rotation: number,
	Alpha: number,
	Radius: number, -- dash centre distance from the screen centre, in screen heights
}

export type State = {
	Level: number, -- speed envelope (0 .. Peak)
	Burst: number, -- squid-form burst (0 .. EnterBurst)
	Intensity: number, -- what is drawn, after the setting scale
	Visible: boolean,
	Lines: number, -- labels shown this frame
	Lanes: number, -- lit lanes on the current tier
	Forced: boolean,
}

export type SpeedLines = {
	SetMotion: (self: SpeedLines, active: boolean, speed: number, color: Color3?) -> (),
	Burst: (self: SpeedLines, strength: number?) -> (),
	SetScale: (self: SpeedLines, scale: number) -> (),
	SetTier: (self: SpeedLines, tier: string) -> (),
	Force: (self: SpeedLines, level: number?) -> (),
	Step: (self: SpeedLines, dt: number) -> (),
	Reset: (self: SpeedLines) -> (),
	GetState: (self: SpeedLines) -> State,
	Destroy: (self: SpeedLines) -> (),
	_gui: ScreenGui,
	_root: Frame,
	_viewport: () -> Vector2,
	_pool: { ImageLabel },
	_layout: { Line },
	_shown: number,
	_lanes: { Lane },
	_tier: string,
	_time: number,
	_level: number,
	_target: number,
	_speed: number,
	_burstPeak: number,
	_burstAge: number,
	_scale: number,
	_forced: number?,
	_intensity: number,
	_color: Color3,
	_tint: Color3,
}

local SpeedLines = {}
SpeedLines.__index = SpeedLines

------------------------------------------------------------------------------------------------
-- Pure helpers (unit-tested by Tests/AudioFX/SpeedLines.spec)
------------------------------------------------------------------------------------------------

local function fract(x: number): number
	return x - math.floor(x)
end

local function smoothstep(edge0: number, edge1: number, x: number): number
	local t = math.clamp((x - edge0) / (edge1 - edge0), 0, 1)
	return t * t * (3 - 2 * t)
end

-- INKWAVE's hash12 (the shader's per-lane random), on doubles.
function SpeedLines.hash12(x: number, y: number): number
	local a, b, c = fract(x * 0.1031), fract(y * 0.1031), fract(x * 0.1031)
	local d = a * (b + 33.33) + b * (c + 33.33) + c * (a + 33.33)
	a += d
	b += d
	c += d
	return fract((a + b) * c)
end

--[[
	The lit lanes of a `count`-sector ring (INKWAVE: 96 sectors, ids -48..47, seed 7). Widths always
	use the BaseLanes sector, so a lower tier draws fewer lines rather than fatter ones.
]]
function SpeedLines.lanes(count: number, seed: number?): { Lane }
	local lanes: { Lane } = {}
	local salt = seed or CFG.Seed
	local half = count // 2
	local sector = TAU / CFG.BaseLanes
	for id = -half, count - half - 1 do
		local h = SpeedLines.hash12(id, salt)
		if h < CFG.LaneCut then
			continue
		end
		local angle = (id + 0.5) / count * TAU
		table.insert(lanes, {
			Cos = math.cos(angle),
			Sin = math.sin(angle),
			Degrees = math.deg(angle),
			K = 1.2 + h,
			V = 2.2 + 2.4 * h,
			C = h * 10,
			HalfWidth = (0.05 + 0.1 * h) * sector * CFG.Width,
		})
	end
	return lanes
end

-- Envelope target for a swim speed in studs/s (INKWAVE: clamp((hs - 6.5) / 5.3, 0, 1) * 0.55, m/s).
function SpeedLines.target(speed: number): number
	if speed ~= speed then
		return 0
	end
	return math.clamp((speed - CFG.MinSpeed) / (CFG.FullSpeed - CFG.MinSpeed), 0, 1) * CFG.Peak
end

-- Radial fade, `radius` in screen heights from the centre (INKWAVE smoothstep(0.42, 1.0, r)).
function SpeedLines.mask(radius: number): number
	return smoothstep(CFG.InnerRadius, CFG.OuterRadius, radius)
end

-- Distance (screen heights) from the centre to the screen edge along the direction (cos, sin).
function SpeedLines.reach(cos: number, sin: number, aspect: number): number
	local x = if math.abs(cos) > 1e-6 then 0.5 * aspect / math.abs(cos) else math.huge
	local y = if math.abs(sin) > 1e-6 then 0.5 / math.abs(sin) else math.huge
	return math.min(x, y)
end

--[[
	Lays the visible dashes out for a `width` x `height` px screen at `time` (seconds) and strength
	`intensity` into `out` (its tables are reused), returning how many lines were written (at most
	`max`). Dash n of a lane covers the radii [(n + s) / K, (n + DashLength + s) / K] with
	s = time * V - C (INKWAVE: mv = fract(r * K - time * V + C) in [0, 0.55]), so it moves outward.
]]
function SpeedLines.layout(lanes: { Lane }, time: number, width: number, height: number, intensity: number, out: { Line }, max: number): number
	if width <= 0 or height <= 0 or intensity <= EPSILON then
		return 0
	end
	local aspect = width / height
	local cx, cy = width * 0.5, height * 0.5
	local inner, dash, gain = CFG.InnerRadius, CFG.DashLength, CFG.Gain
	local count = 0
	for _, lane in lanes do
		local reach = SpeedLines.reach(lane.Cos, lane.Sin, aspect)
		if reach <= inner then
			continue
		end
		local k = lane.K
		local shift = time * lane.V - lane.C
		local length = dash / k
		for n = math.ceil(inner * k - shift - dash), math.floor(reach * k - shift) do
			local start = (n + shift) / k
			local centre = start + length * 0.5
			local alpha = intensity * gain * SpeedLines.mask(centre)
			if alpha < 0.01 then
				continue
			end
			if count >= max then
				return count
			end
			count += 1
			local line = out[count]
			if line == nil then
				line = { X = 0, Y = 0, Length = 0, Thickness = 0, Rotation = 0, Alpha = 0, Radius = 0 }
				out[count] = line
			end
			line.X = cx + lane.Cos * centre * height
			line.Y = cy + lane.Sin * centre * height
			line.Length = length * height
			line.Thickness = math.max(MIN_THICKNESS, 2 * lane.HalfWidth * (start + length) * height)
			line.Rotation = lane.Degrees
			line.Alpha = math.min(1, alpha)
			line.Radius = centre
		end
	end
	return count
end

------------------------------------------------------------------------------------------------
-- Object
------------------------------------------------------------------------------------------------

-- `viewport` returns the screen size in px (default: the gui's AbsoluteSize; specs pass a fixed size).
function SpeedLines.new(playerGui: Instance, viewport: (() -> Vector2)?): SpeedLines
	local self = setmetatable({}, SpeedLines) :: any
	local gui = Instance.new("ScreenGui")
	gui.Name = GUI_NAME
	gui.ResetOnSpawn = false
	gui.IgnoreGuiInset = true
	gui.ScreenInsets = Enum.ScreenInsets.None -- full bleed: the lines reach the real screen corners
	gui.DisplayOrder = CFG.DisplayOrder
	gui.ZIndexBehavior = Enum.ZIndexBehavior.Sibling
	gui.Enabled = false
	local root = Instance.new("Frame")
	root.Name = "Lines"
	root.BackgroundTransparency = 1
	root.BorderSizePixel = 0
	root.Size = UDim2.fromScale(1, 1)
	root.Parent = gui
	gui.Parent = playerGui

	self._gui = gui
	self._root = root
	self._viewport = viewport or function(): Vector2
		return root.AbsoluteSize
	end
	self._pool = {}
	self._layout = {}
	self._shown = 0
	self._tier = "Medium"
	self._lanes = SpeedLines.lanes((CFG.Lanes :: any).Medium)
	self._time = 0
	self._level = 0
	self._target = 0
	self._speed = 0
	self._burstPeak = 0
	self._burstAge = math.huge
	self._scale = 1
	self._forced = nil
	self._intensity = 0
	self._color = WHITE
	self._tint = WHITE
	return self :: SpeedLines
end

-- Every frame: whether the local squid is swimming in its ink, its speed (studs/s) and its ink colour.
function SpeedLines.SetMotion(self: SpeedLines, active: boolean, speed: number, color: Color3?)
	self._speed = if speed == speed then math.max(0, speed) else 0
	self._target = if active then SpeedLines.target(self._speed) else 0
	if color and color ~= self._color then
		self._color = color
		self._tint = color:Lerp(WHITE, CFG.WhiteMix)
	end
end

local function burstValue(self: SpeedLines): number
	local age = self._burstAge
	local total = math.max(CFG.EnterBurstTime, BURST_ATTACK + EPSILON)
	if age >= total then
		return 0
	end
	return self._burstPeak * math.min(1, age / BURST_ATTACK) * (1 - age / total)
end

-- The whoosh when the player turns into a squid: full strength at a run, half from a standstill.
function SpeedLines.Burst(self: SpeedLines, strength: number?)
	local k = 0.5 + 0.5 * math.clamp(self._speed / CFG.EnterBurstSpeed, 0, 1)
	local peak = (strength or CFG.EnterBurst) * k
	if peak <= EPSILON then
		return
	end
	self._burstPeak = math.max(peak, burstValue(self))
	self._burstAge = 0
end

-- The CameraShake setting (0..1): motion-sensitive players can turn the lines down or off.
function SpeedLines.SetScale(self: SpeedLines, scale: number)
	self._scale = if scale == scale then math.clamp(scale, 0, 1) else 1
end

function SpeedLines.SetTier(self: SpeedLines, tier: string)
	local count = (CFG.Lanes :: any)[tier]
	if tier == self._tier or type(count) ~= "number" then
		return
	end
	self._tier = tier
	self._lanes = SpeedLines.lanes(count)
end

-- Studio previews and specs: hold the strength at `level` (nil releases it).
function SpeedLines.Force(self: SpeedLines, level: number?)
	self._forced = if type(level) == "number" and level == level then math.max(0, level) else nil
end

local function hideFrom(self: SpeedLines, first: number)
	for index = first, self._shown do
		local label = self._pool[index]
		if label and label.Visible then
			label.Visible = false
		end
	end
end

function SpeedLines.Step(self: SpeedLines, dt: number)
	self._time += dt
	local target = self._target
	local rate = if target > self._level then CFG.Rise else CFG.Fall
	self._level += (target - self._level) * (1 - math.exp(-rate * dt))
	if target <= 0 and self._level < EPSILON then
		self._level = 0
	end
	self._burstAge += dt

	local intensity = (self._forced or math.max(self._level, burstValue(self))) * self._scale
	self._intensity = intensity
	local visible = intensity > EPSILON
	if self._gui.Enabled ~= visible then
		self._gui.Enabled = visible
	end
	if not visible then
		if self._shown > 0 then
			hideFrom(self, 1)
			self._shown = 0
		end
		return
	end

	local size = self._viewport()
	local count = SpeedLines.layout(self._lanes, self._time, size.X, size.Y, intensity, self._layout, CFG.MaxLines)
	local tint = self._tint
	for index = 1, count do
		local line = self._layout[index]
		local label = self._pool[index]
		if (label :: ImageLabel?) == nil then
			label = Instance.new("ImageLabel")
			label.Name = "Line"
			label.BackgroundTransparency = 1
			label.BorderSizePixel = 0
			label.AnchorPoint = Vector2.new(0.5, 0.5)
			label.Image = CFG.Image
			label.ScaleType = Enum.ScaleType.Stretch
			label.ImageColor3 = tint
			label.Parent = self._root
			self._pool[index] = label
		end
		label.Position = UDim2.fromOffset(line.X, line.Y)
		label.Size = UDim2.fromOffset(line.Length, line.Thickness)
		label.Rotation = line.Rotation
		label.ImageTransparency = 1 - line.Alpha
		if label.ImageColor3 ~= tint then
			label.ImageColor3 = tint
		end
		if not label.Visible then
			label.Visible = true
		end
	end
	if count < self._shown then
		hideFrom(self, count + 1)
	end
	self._shown = count
end

function SpeedLines.Reset(self: SpeedLines)
	self._level = 0
	self._target = 0
	self._burstPeak = 0
	self._burstAge = math.huge
	self._forced = nil
	self:Step(0)
end

function SpeedLines.GetState(self: SpeedLines): State
	return {
		Level = self._level,
		Burst = burstValue(self),
		Intensity = self._intensity,
		Visible = self._gui.Enabled,
		Lines = self._shown,
		Lanes = #self._lanes,
		Forced = self._forced ~= nil,
	}
end

function SpeedLines.Destroy(self: SpeedLines)
	self._gui:Destroy()
end

return SpeedLines
