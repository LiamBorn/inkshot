--!strict
--[[
	SettingsInk — the ink splats of the FinalSettings screen (reference/final_settings/PLAN.md §5a, I1-I10 without the
	Account parts), on top of Client.UI.InkSplat: its landing / burst / dry curves, presets, splat art, droplet curves
	and graphics tiers. User requests 2026-11-02: "Add ink splat effects", "Scale down the splat effect" (Size 0.6) and
	the selected-tab splat that moves with the selection and lands on the new tab (build/CONTRACT.md §0).
	The numbers are the preview's makeFx (reference/final_settings/preview/settings.js, the videos the user approved):
	splats land or burst BEHIND what they react to, droplets fly over everything in the overlay layer, and the ink runs
	at the kit's TimeScale (4) while the controls keep their fast pace.

	SettingsInk.new(layer, opts?) -> Ink     layer: the overlay the droplets fly in (SettingsInk.layer / InkSplat.layer;
	                                         given a ScreenGui, one is made in it). opts, all optional:
	  Size = 0.6                             one knob (D26): splats x Size, droplets round(n x (0.5 + 0.5 Size)), smaller, closer
	  Tier: () -> string                     "Low" | "Medium" | "High": High all, Medium 60 %, Low none (default: the kit's tier)
	  Reduced: boolean                       reduced motion: the kit's plain fades, no droplets
	  Pixel: () -> number                    screen px per design px for the droplets (default: layer height / 1080)
	  Clock: () -> number                    the screen's clock (default: the `now` Step last got, run on in real time)
	  Seed: number                           fixed randomness (specs, previews)
	ink:Press(target, color?, drops?, size?) I3 / I5 / I8 deny: a splat bursts behind it (x0.35 -> x1 -> x1.12, fading)
	ink:Land(target, color?, opts?)          I6 / I8: a splat lands behind it (one overshoot), sits, then fades
	ink:Land(SelectedSplat, color?, { Preset = "Stamp", Drops = 8 })
	                                         I1 / I2: the template's SelectedSplat (or any target with Self = true)
	                                         lands ITSELF: a UIScale "InkLand" + a Rotation offset, no fade, both put
	                                         back when it rests; Self = false lays a splat behind it instead
	ink:Spray(at, n?, color?, opts?)         droplets only, from a GuiObject (0.7 x its size out) or a point (opts.Radius)
	ink:Flick(target, color?, n?)            I4: a few droplets flick off (hover, gamepad select, a stepper)
	ink:Dot(target, color?, n?)              I7: a small plop of ink under the slider knob
	ink:Toast(toast, hold?, opts?)           I9: shows the toast, lands it like a splat over a darker-then-green flash,
	                                         holds `hold` s (SettingsMotion.T.Save.ToastHold), dries and hides it;
	                                         { Move = false }: only the ink (the screen moves the toast itself)
	ink:OpenFlash(panel, delay?)             I1: two splats fitted to the panel land behind it, dark then green, 0.06 s in
	ink:Close(seconds?)                      I10: everything dries (the kit's Dry: x0.85 while it fades) and is gone
	                                         within `seconds` (default M13's close, SettingsMotion.T.Close.Screen)
	ink:Step(now?) -> busy  ink:IsBusy()  ink:Count()  ink:Inspect()  ink:Clear()  ink:Destroy()
	Land options:
	  Preset   "Splat" (default) | "Panel" | "Stamp" | "Dot" (InkSplat.Presets; "Stamp" for a self landing)
	  Size     x the target's longer side x the knob (default 1.4); with Fit, x its width and no knob
	  Fit      stretched to the target's own box (SizeH x its height), turned 0° / 180° only
	  Flash    a darker splat first, the colour 0.05 kit s later at x0.97
	  Hold     kit s it sits once at rest (default 0.3), then Fade kit s to nothing (default 0.35)
	  Drops    the full-size droplet count (the knob throws round(n x 0.8), the tier trims that)
	  Behind   the GuiObject it draws just under (default the target; false = over everything, in the overlay)
	  Delay    real s before it starts; Self lands the target itself (default: true for the SelectedSplat)
	Counts are the preview's full-size ones, so its numbers carry over (SAVE 8, BACK red 7, the selected splat 8 = 6
	thrown). Nothing here connects to anything: the screen calls Step from its own Step (last, after its fades), and
	Step returns at once when nothing is live. Finished splats are destroyed and pooled droplets rest at transparency
	1, so a screen fade never records one.
	Owner: fs-ink session (reference/final_settings/build/ink/CHANGES.md).
]]

local InkSplat = require(script.Parent.Parent.Parent.Parent.Parent.UI.InkSplat) -- Client.UI
local SettingsMotion = require(script.Parent.SettingsMotion)

type Preset = InkSplat.Preset

export type LandOptions = {
	Preset: (string | Preset)?,
	Size: number?,
	SizeH: number?,
	Fit: boolean?,
	Flash: boolean?,
	Hold: number?,
	Fade: number?,
	Drops: number?,
	Behind: (GuiObject | boolean)?,
	Delay: number?,
	Self: boolean?,
}

export type SprayOptions = { Radius: number?, Delay: number? }

export type ToastOptions = { Move: boolean? }

export type Options = {
	Size: number?,
	Tier: (() -> string)?,
	Reduced: boolean?,
	Pixel: (() -> number)?,
	Clock: (() -> number)?,
	Seed: number?,
}

local SettingsInk = {}

-- the ink colours (PLAN.md §5a, D24): the settings green, a darker green under a flash, red for "no"
SettingsInk.Colors = {
	Green = SettingsMotion.C.Green,
	Dark = SettingsMotion.C.Dark,
	Red = SettingsMotion.C.Red,
}
SettingsInk.Size = 0.6 -- (2026-11-02, user: "Scale down the splat effect") D26
SettingsInk.LayerName = "SettingsInk"
SettingsInk.ScaleName = "InkLand" -- the UIScale a landing target or the toast wears while it lands
SettingsInk.SelectedName = "SelectedSplat" -- the template's selected-tab splat (CONTRACT.md §3): it lands itself
SettingsInk.Presets = InkSplat.Presets

-- The preview's makeFx numbers. Times are kit seconds (x InkSplat.TimeScale) unless named real.
local LAND_SIZE = 1.4 -- a landing splat, x the target's longer side
local PRESS_SIZE, PRESS_DROPS, PRESS_REACH = 1.5, 7, 0.55
local HOLD, FADE = 0.3, 0.35 -- a landed splat sits, then fades (alpha 1 - v^2)
local FLASH_LAG, FLASH_SHRINK = 0.05, 0.97 -- the colour lands after (and a little inside) its darker flash
local DROP_LAG = 0.04 -- droplets leave a landing this long after it starts
local DROP_SIZE = 10 -- design px at full size (x 0.6 .. 1.4)
local DROP_HOLD, DROP_FADE, DROP_DRAG, DROP_GRAVITY = 0.6, 0.3, 14, 14 -- 0.25 s in the air + 0.35 .. 0.55 sitting
local FLICK_DROPS, FLICK_SIZE, FLICK_SPREAD, FLICK_REACH = 3, 7, 0.6, 70 -- reach: design px at most
local DOT_DROPS, DOT_SIZE, DOT_HOLD, DOT_FADE, DOT_REACH = 3, 2.2, 0.15, 0.3, 1.6
local SELF_REACH, SPRAY_DROPS = 0.7, 8 -- a landing target throws its droplets from 0.7 x its size (the preview's spray)
local OPEN = { Delay = 0.06, Size = 1.3, SizeH = 1.36, Hold = 0.3, Fade = 0.35 } -- I1: Delay is real s
local TOAST = { Size = 0.92, Drops = 10, Turn = -8, In = 0.06, Dry = 0.16 } -- In / Dry: real s
local DESIGN_HEIGHT = 1080

type DropOptions = { Size: number?, Spread: number?, Delay: number? }

type Holder = { Frame: Frame, Live: number }

type Piece = {
	Image: ImageLabel,
	Holder: Holder,
	Burst: boolean,
	Preset: Preset,
	Start: number,
	Sign: number,
	Turn: number, -- its own rotation (degrees)
	Width: number, -- the holder's scale units, at rest
	Height: number,
	Hold: number,
	Fade: number,
	DryAt: number?,
	DryRate: number?, -- the kit's Dry runs this many times faster (a close)
}

type PieceSpec = {
	Color: Color3,
	Preset: Preset,
	Burst: boolean,
	Start: number,
	Fit: boolean,
	Size: number,
	Hold: number,
	Fade: number,
	ZIndex: number,
}

type Droplet = {
	Frame: Frame,
	Drop: InkSplat.Drop,
	Options: InkSplat.SprayOptions,
	Start: number,
	Centre: Vector2, -- px in the layer
	Radius: number,
	Pixel: number,
	Ends: number,
	DryAt: number?,
	DryRate: number?,
}

-- a target landing itself, or the toast: our UIScale (or its Size, when it already wears someone else's UIScale)
type Posed = {
	Target: GuiObject,
	Scale: UIScale?,
	BaseSize: UDim2?,
	BaseRotation: number,
	Current: number,
}

type Landing = Posed & { Preset: Preset, Sign: number, Start: number, StopAt: number? }

type Base = { Instance: Instance, Property: string, Value: number }

type ToastState = Posed & { Bases: { Base }, Start: number, DryAt: number, Pieces: { Piece } }

local function outQuart(u: number): number
	return 1 - (1 - u) ^ 4
end

local function presetOf(value: any, fallback: string): Preset
	if type(value) == "table" then
		return value :: Preset
	end
	local presets = InkSplat.Presets :: any
	return (if type(value) == "string" then presets[value] else nil) or presets[fallback]
end

local function hasLayout(container: Instance): boolean
	for _, child in container:GetChildren() do
		if child:IsA("UIGridStyleLayout") then
			return true
		end
	end
	return false
end

-- the box something is drawn in (a Folder passes through to the GuiObject above it)
local function frameOf(container: Instance): Instance?
	local at: Instance? = container
	while at ~= nil and at:IsA("Folder") do
		at = at.Parent
	end
	if at ~= nil and (at:IsA("GuiObject") or at:IsA("LayerCollector")) then
		return at
	end
	return nil
end

local function boxOf(target: GuiObject): (Vector2, Vector2)
	local size = target.AbsoluteSize
	return target.AbsolutePosition + size / 2, size
end

-- a target's size without the UIScale it wears itself (ours, or the screen's own pop / landing scale)
local function restBox(target: GuiObject): (Vector2, Vector2)
	local centre, size = boxOf(target)
	local own = target:FindFirstChildWhichIsA("UIScale")
	if own ~= nil and own.Scale > 0.05 then
		size /= own.Scale
	end
	return centre, size
end

local function closeTime(): number
	local spec = SettingsMotion.T.Close.Screen
	return (spec.Delay or 0) + spec.Time
end

local function ownScale(target: GuiObject): UIScale?
	local mine = target:FindFirstChild(SettingsInk.ScaleName)
	if mine ~= nil and mine:IsA("UIScale") then
		return mine
	end
	if target:FindFirstChildWhichIsA("UIScale") ~= nil then
		return nil
	end
	local scale = Instance.new("UIScale")
	scale.Name = SettingsInk.ScaleName
	scale.Archivable = false
	scale.Parent = target
	return scale
end

local function posed(target: GuiObject): Posed
	local scale = ownScale(target)
	return {
		Target = target,
		Scale = scale,
		BaseSize = if scale == nil then target.Size else nil,
		BaseRotation = target.Rotation,
		Current = 1,
	}
end

local function pose(item: Posed, scale: number, turn: number)
	local target = item.Target
	local own = item.Scale
	local base = item.BaseSize
	if own ~= nil then
		own.Scale = scale
	elseif base ~= nil then
		target.Size = UDim2.new(base.X.Scale * scale, base.X.Offset * scale, base.Y.Scale * scale, base.Y.Offset * scale)
	end
	target.Rotation = item.BaseRotation + turn
	item.Current = scale
end

local function unpose(item: Posed)
	local own = item.Scale
	local base = item.BaseSize
	if own ~= nil then
		own:Destroy()
	elseif base ~= nil then
		item.Target.Size = base
	end
	item.Target.Rotation = item.BaseRotation
end

-- the toast's own see-through values (those under 1, as UiScreens.Transitions records them), to fade it by
local function captureBases(root: Instance): { Base }
	local list: { Base } = {}
	local function keep(instance: Instance, property: string)
		local value = (instance :: any)[property]
		if type(value) == "number" and value < 1 then
			table.insert(list, { Instance = instance, Property = property, Value = value })
		end
	end
	local function add(instance: Instance)
		if instance:IsA("GuiObject") then
			keep(instance, "BackgroundTransparency")
			if instance:IsA("TextLabel") or instance:IsA("TextButton") or instance:IsA("TextBox") then
				keep(instance, "TextTransparency")
				keep(instance, "TextStrokeTransparency")
			elseif instance:IsA("ImageLabel") or instance:IsA("ImageButton") then
				keep(instance, "ImageTransparency")
			end
		elseif instance:IsA("UIStroke") then
			keep(instance, "Transparency")
		end
	end
	add(root)
	for _, descendant in root:GetDescendants() do
		add(descendant)
	end
	return list
end

local function showBases(bases: { Base }, alpha: number)
	local hidden = 1 - math.clamp(alpha, 0, 1)
	for _, base in bases do
		(base.Instance :: any)[base.Property] = base.Value + (1 - base.Value) * hidden
	end
end

-- the kit's Dry, `rate` times faster (a close drying everything within the screen's own close)
local function dried(since: number, rate: number?, reduced: boolean): (InkSplat.Pose, boolean)
	local k = rate or 1
	return InkSplat.dry(since * k, reduced), since * k >= InkSplat.dryEnd(reduced)
end

local Ink = {}
Ink.__index = Ink

type InkFields = {
	_layer: GuiObject,
	_knob: number,
	_tier: (() -> string)?,
	_reduced: boolean,
	_pixel: (() -> number)?,
	_clock: (() -> number)?,
	_lastNow: number?,
	_lastAt: number,
	_random: Random,
	_pieces: { Piece },
	_drops: { Droplet },
	_pool: { Frame },
	_landings: { [GuiObject]: Landing },
	_toasts: { [GuiObject]: ToastState },
	_holders: number,
	_destroyed: boolean,
}

export type Ink = typeof(setmetatable({} :: InkFields, Ink))

-- The overlay the droplets fly in: a full-size, see-through, non-archivable frame in `parent` (found again by name).
function SettingsInk.layer(parent: Instance, zIndex: number?): Frame
	return InkSplat.layer(parent, SettingsInk.LayerName, zIndex or 100)
end

function SettingsInk.new(layer: Instance, opts: Options?): Ink
	local o: Options = opts or {}
	local overlay: GuiObject = if layer:IsA("GuiObject") then layer :: any else SettingsInk.layer(layer)
	local fields: InkFields = {
		_layer = overlay,
		_knob = o.Size or SettingsInk.Size,
		_tier = o.Tier,
		_reduced = o.Reduced == true,
		_pixel = o.Pixel,
		_clock = o.Clock,
		_lastNow = nil,
		_lastAt = 0,
		_random = if o.Seed ~= nil then Random.new(o.Seed) else Random.new(),
		_pieces = {},
		_drops = {},
		_pool = {},
		_landings = {},
		_toasts = {},
		_holders = 0,
		_destroyed = false,
	}
	return setmetatable(fields, Ink)
end

------------------------------------------------------------------------------------------------------------ helpers
-- The screen's time: its Clock if it gave one, else the `now` Step last got, run on in real time (os.clock before
-- the first Step), so a moment fired between frames is timed on the screen's own clock.
function Ink._now(self: Ink): number
	local clock = self._clock
	if clock ~= nil then
		return clock()
	end
	local last = self._lastNow
	if last == nil then
		return os.clock()
	end
	return last + (os.clock() - self._lastAt)
end

-- The kit's tier rule (InkSplat.dropletCount) on our own tier source, so the shared kit is never configured.
function Ink._count(self: Ink, full: number): number
	if full <= 0 then
		return 0
	end
	local source = self._tier
	if source ~= nil then
		local ok, value = pcall(source)
		if ok and value == "Low" then
			return 0
		elseif ok and value == "Medium" then
			return math.max(1, math.floor(full * 0.6 + 0.5))
		elseif ok and value == "High" then
			return full
		end
	end
	return InkSplat.dropletCount(full)
end

function Ink._pixelNow(self: Ink): number
	local source = self._pixel
	if source ~= nil then
		local ok, value = pcall(source)
		if ok and type(value) == "number" and value > 0 then
			return value
		end
	end
	return math.max(self._layer.AbsoluteSize.Y, 1) / DESIGN_HEIGHT
end

-- A see-through frame for one splat, centred at `centre` (absolute px), `box` px big: just under `behind` in its
-- parent (climbing out of auto-layouts and scrolling frames, which would move or clip it), or in the overlay.
function Ink._holder(self: Ink, behind: GuiObject?, centre: Vector2, box: Vector2): Holder?
	local container: Instance = self._layer
	local zIndex = 1
	if behind ~= nil then
		local below: GuiObject = behind
		local parent: Instance? = behind.Parent
		while parent ~= nil and parent:IsA("GuiObject") and (parent:IsA("ScrollingFrame") or hasLayout(parent)) do
			below = parent :: any
			parent = parent.Parent
		end
		if parent ~= nil and frameOf(parent) ~= nil and not hasLayout(parent) then
			container = parent
			zIndex = below.ZIndex - 1 -- ties go to the later child: just under `below`, over the rest
		end
	end
	local frame = frameOf(container)
	if frame == nil then
		return nil
	end
	local origin: Vector2 = (frame :: any).AbsolutePosition
	local extent: Vector2 = (frame :: any).AbsoluteSize
	if extent.X <= 0 or extent.Y <= 0 or box.X <= 0 or box.Y <= 0 then
		return nil
	end
	local holder = Instance.new("Frame")
	holder.Name = "InkSplat"
	holder.Archivable = false
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.Position = UDim2.fromScale((centre.X - origin.X) / extent.X, (centre.Y - origin.Y) / extent.Y)
	holder.Size = UDim2.fromScale(box.X / extent.X, box.Y / extent.Y) -- scale units: right under any UIScale
	holder.ZIndex = zIndex
	holder.Active = false
	holder.Selectable = false
	holder:SetAttribute("InkSplatFx", true)
	holder.Parent = container
	self._holders += 1
	return { Frame = holder, Live = 0 }
end

function Ink._piece(self: Ink, holder: Holder, spec: PieceSpec): Piece
	local art = InkSplat.Art.Splats
	local random = self._random
	local image = Instance.new("ImageLabel")
	image.Name = "Ink"
	image.Archivable = false
	image.BackgroundTransparency = 1
	image.BorderSizePixel = 0
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(spec.Size, spec.Size)
	image.Image = art[random:NextInteger(1, #art)]
	image.ImageColor3 = spec.Color
	image.ImageTransparency = 1
	image.ScaleType = Enum.ScaleType.Stretch
	image.ZIndex = spec.ZIndex
	image.Active = false
	image.Selectable = false
	-- a fitted (stretched) splat keeps its orientation: turning a wide box would swing its lobes up and down
	local turn = if spec.Fit then (if random:NextNumber() < 0.5 then 0 else 180) else random:NextNumber() * 360
	local sign = if spec.Fit then 0 elseif random:NextNumber() < 0.5 then -1 else 1
	image.Rotation = turn
	image.Parent = holder.Frame
	holder.Live += 1
	local piece: Piece = {
		Image = image,
		Holder = holder,
		Burst = spec.Burst,
		Preset = spec.Preset,
		Start = spec.Start,
		Sign = sign,
		Turn = turn,
		Width = spec.Size,
		Height = spec.Size,
		Hold = spec.Hold,
		Fade = spec.Fade,
		DryAt = nil,
		DryRate = nil,
	}
	table.insert(self._pieces, piece)
	return piece
end

function Ink._removePiece(self: Ink, index: number)
	local piece = table.remove(self._pieces, index) :: Piece
	piece.Image:Destroy()
	local holder = piece.Holder
	holder.Live -= 1
	if holder.Live <= 0 then
		holder.Frame:Destroy()
		self._holders -= 1
	end
end

-- A landing splat for a target centred at `centre`, `extent` px (a darker flash first with Flash), behind `behind`.
function Ink._lay(self: Ink, behind: GuiObject?, centre: Vector2, extent: Vector2, color: Color3, o: LandOptions, start: number): { Piece }
	local size = o.Size or LAND_SIZE
	local box: Vector2
	if o.Fit then
		box = Vector2.new(size * extent.X, (o.SizeH or size) * extent.Y)
	else
		local side = size * self._knob * math.max(extent.X, extent.Y)
		box = Vector2.new(side, side)
	end
	local holder = self:_holder(behind, centre, box)
	if holder == nil then
		return {}
	end
	local spec: PieceSpec = {
		Color = color,
		Preset = presetOf(o.Preset, "Splat"),
		Burst = false,
		Start = start,
		Fit = o.Fit == true,
		Size = 1,
		Hold = o.Hold or HOLD,
		Fade = o.Fade or FADE,
		ZIndex = 2,
	}
	if not o.Flash then
		return { self:_piece(holder, spec) }
	end
	local flash = table.clone(spec)
	flash.Color = SettingsInk.Colors.Dark
	flash.ZIndex = 1
	local first = self:_piece(holder, flash)
	spec.Start = start + InkSplat.scaled(FLASH_LAG)
	spec.Size = FLASH_SHRINK
	return { first, self:_piece(holder, spec) }
end

-- Droplets the way the preview throws them: from 0.9 of `radius` x the knob round `centre` (absolute px), `full`
-- of them at full size (the knob throws round(n x (0.5 + 0.5 Size)), the graphics tier trims that).
function Ink._spray(self: Ink, centre: Vector2, radius: number, full: number?, color: Color3, o: DropOptions?)
	local n = full or 0
	if self._destroyed or self._reduced or n <= 0 then
		return
	end
	local knob = self._knob
	local count = self:_count(math.max(2, math.floor(n * (0.5 + 0.5 * knob) + 0.5)))
	if count <= 0 then
		return
	end
	local d: DropOptions = o or {}
	local size = (d.Size or DROP_SIZE) * (0.4 + 0.6 * knob)
	local spread = d.Spread or 1
	local options: InkSplat.SprayOptions = {
		Start = 0.9,
		Distance = { 0.15 * spread, 0.6 * spread },
		Size = { size * 0.6, size * 1.4 },
		Hold = DROP_HOLD,
		Fade = DROP_FADE,
		Drag = DROP_DRAG,
		Gravity = DROP_GRAVITY,
	}
	local layer = self._layer
	local pixel = self:_pixelNow()
	local start = self:_now() + (d.Delay or 0)
	local at = centre - layer.AbsolutePosition
	for _, drop in InkSplat.drops(count, options, self._random:NextInteger(1, 2147483646)) do
		local frame = table.remove(self._pool)
		if frame == nil then
			local made = Instance.new("Frame")
			made.Name = "Droplet"
			made.Archivable = false
			made.BorderSizePixel = 0
			made.AnchorPoint = Vector2.new(0.5, 0.5)
			made.Active = false
			made.Selectable = false
			made.ZIndex = 2
			local corner = Instance.new("UICorner")
			corner.CornerRadius = UDim.new(0.5, 0)
			corner.Parent = made
			made.Parent = layer
			frame = made
		end
		local droplet = frame :: Frame
		droplet.BackgroundColor3 = color
		droplet.BackgroundTransparency = 1
		droplet.Visible = false
		table.insert(self._drops, {
			Frame = droplet,
			Drop = drop,
			Options = options,
			Start = start,
			Centre = at,
			Radius = radius * knob,
			Pixel = pixel,
			Ends = start + InkSplat.dropEnd(drop, options),
			DryAt = nil,
			DryRate = nil,
		})
	end
end

function Ink._recycle(self: Ink, frame: Frame)
	frame.Visible = false
	frame.BackgroundTransparency = 1
	table.insert(self._pool, frame)
end

------------------------------------------------------------------------------------------------------------ moments
-- I3 / I5 / I8 deny: a splat bursts behind `target` (x `size` of its longer side x the knob), `drops` droplets.
function Ink.Press(self: Ink, target: GuiObject, color: Color3?, drops: number?, size: number?)
	if self._destroyed then
		return
	end
	local centre, extent = boxOf(target)
	if extent.X <= 0 or extent.Y <= 0 then
		return
	end
	local ink = color or SettingsInk.Colors.Green
	local k = size or PRESS_SIZE
	local side = k * self._knob * math.max(extent.X, extent.Y)
	local holder = self:_holder(target, centre, Vector2.new(side, side))
	if holder ~= nil then
		self:_piece(holder, {
			Color = ink,
			Preset = InkSplat.Presets.Splat,
			Burst = true,
			Start = self:_now(),
			Fit = false,
			Size = 1,
			Hold = 0,
			Fade = 0,
			ZIndex = 2,
		})
	end
	self:_spray(centre, math.max(extent.X, extent.Y) / 2 * k * PRESS_REACH, drops or PRESS_DROPS, ink, nil)
end

-- I6 / I8 (and the panel, the toast): a splat lands behind `target`, sits and fades. The template's SelectedSplat
-- (or any target with Self = true) lands itself instead (I1 / I2).
function Ink.Land(self: Ink, target: GuiObject, color: Color3?, opts: LandOptions?)
	if self._destroyed then
		return
	end
	local o: LandOptions = opts or {}
	local own = if o.Self ~= nil then o.Self else target.Name == SettingsInk.SelectedName
	if own then
		self:_landSelf(target, color, o)
		return
	end
	local centre, extent = boxOf(target)
	if extent.X <= 0 or extent.Y <= 0 then
		return
	end
	local ink = color or SettingsInk.Colors.Green
	local delay = math.max(o.Delay or 0, 0)
	local wanted: any = o.Behind
	local behind: GuiObject? = target
	if wanted == false then
		behind = nil -- over everything, in the overlay
	elseif typeof(wanted) == "Instance" and wanted:IsA("GuiObject") then
		behind = wanted
	end
	self:_lay(behind, centre, extent, ink, o, self:_now() + delay)
	if (o.Drops or 0) > 0 then
		local reach = math.max(extent.X, extent.Y) / 2 * (o.Size or LAND_SIZE) * 0.5
		self:_spray(centre, reach, o.Drops, ink, { Delay = delay + InkSplat.scaled(DROP_LAG) })
	end
end

-- I1 / I2: the target itself lands (the kit's preset, Stamp by default: x1.6 -> x0.96 -> x1, turning in) and throws
-- droplets. It takes its start pose at once and waits there through a Delay. A new landing restarts a running one.
function Ink._landSelf(self: Ink, target: GuiObject, color: Color3?, o: LandOptions)
	local landing = self._landings[target]
	if landing == nil then
		local made = posed(target) :: Landing
		made.Preset = presetOf(o.Preset, "Stamp")
		made.Sign = 1
		made.Start = 0
		landing = made
		self._landings[target] = made
	end
	local item = landing :: Landing
	local centre, extent = boxOf(target)
	extent /= math.max(item.Current, 0.05) -- measured at rest (a landing under way is scaled)
	local delay = math.max(o.Delay or 0, 0)
	item.Preset = presetOf(o.Preset, "Stamp")
	item.Sign = if self._random:NextNumber() < 0.5 then -1 else 1
	item.Start = self:_now() + delay
	item.StopAt = nil
	local start = InkSplat.land(0, item.Preset, item.Sign, nil, self._reduced)
	pose(item, start.Scale, start.Rotation)
	if (o.Drops or 0) > 0 and extent.X > 0 and extent.Y > 0 then
		local reach = SELF_REACH * math.max(extent.X, extent.Y)
		self:_spray(centre, reach, o.Drops, color or SettingsInk.Colors.Green, { Delay = delay + InkSplat.scaled(DROP_LAG) })
	end
end

-- Droplets only (the preview's spray), `n` at full size: from a GuiObject, 0.7 x its size out (a splat the screen
-- lands itself), or from a point in absolute px with opts.Radius (px, before the knob). opts.Delay: real s.
function Ink.Spray(self: Ink, at: GuiObject | Vector2, n: number?, color: Color3?, opts: SprayOptions?)
	if self._destroyed then
		return
	end
	local o: SprayOptions = opts or {}
	local centre: Vector2
	local radius: number
	if typeof(at) == "Vector2" then
		centre, radius = at :: any, o.Radius or 0
	else
		local target = at :: GuiObject
		local middle, extent = restBox(target)
		if extent.X <= 0 or extent.Y <= 0 then
			return
		end
		centre, radius = middle, o.Radius or SELF_REACH * math.max(extent.X, extent.Y)
	end
	self:_spray(centre, radius, n or SPRAY_DROPS, color or SettingsInk.Colors.Green, { Delay = o.Delay })
end

-- I4: 2-3 small droplets flick off `target` once (hover, gamepad select, a stepper).
function Ink.Flick(self: Ink, target: GuiObject, color: Color3?, n: number?)
	if self._destroyed then
		return
	end
	local centre, extent = boxOf(target)
	if extent.X <= 0 or extent.Y <= 0 then
		return
	end
	local reach = math.min(math.max(extent.X, extent.Y) / 2, FLICK_REACH * self:_pixelNow()) * 0.9
	self:_spray(centre, reach, n or FLICK_DROPS, color or SettingsInk.Colors.Green, { Size = FLICK_SIZE, Spread = FLICK_SPREAD })
end

-- I7: a small plop of ink under `target` (the slider knob on release), with droplets.
function Ink.Dot(self: Ink, target: GuiObject, color: Color3?, n: number?)
	if self._destroyed then
		return
	end
	local centre, extent = boxOf(target)
	if extent.X <= 0 or extent.Y <= 0 then
		return
	end
	local ink = color or SettingsInk.Colors.Green
	self:_lay(target, centre, extent, ink, { Preset = "Dot", Size = DOT_SIZE, Hold = DOT_HOLD, Fade = DOT_FADE }, self:_now())
	self:_spray(centre, math.max(extent.X, extent.Y) / 2 * DOT_REACH, n or DOT_DROPS, ink, { Size = FLICK_SIZE })
end

-- I1: two splats fitted to the panel (1.30 x its width, 1.36 x its height) land behind it, dark then green, so
-- only a rim of lobes peeks out; `delay` real s after the call (default 0.06, the preview's: call it at M1's start).
function Ink.OpenFlash(self: Ink, panel: GuiObject, delay: number?)
	self:Land(panel, SettingsInk.Colors.Green, {
		Flash = true,
		Fit = true,
		Size = OPEN.Size,
		SizeH = OPEN.SizeH,
		Preset = "Panel",
		Hold = OPEN.Hold,
		Fade = OPEN.Fade,
		Behind = panel,
		Delay = if delay ~= nil then delay else OPEN.Delay,
		Self = false,
	})
end

-- I9: shows `toast` and lands it like a splat (x0.2 -> x1.12 -> x1, turning in from -8°, in over 0.06 s) over a
-- darker-then-green flash with 10 droplets; after `hold` real s it dries (x0.85 while fading, 0.16 s) and hides,
-- and its ink dries with it (the kit's Dry). Its own see-through values are put back each time it hides. Call it
-- with the toast at rest; a second call while one shows starts it again. { Move = false }: only the ink (held for
-- `hold`, then dried), for a screen that moves the toast itself (measured without the UIScale the toast wears).
function Ink.Toast(self: Ink, toast: GuiObject, hold: number?, opts: ToastOptions?)
	if self._destroyed then
		return
	end
	local now = self:_now()
	local seconds = if hold ~= nil then hold else SettingsMotion.T.Save.ToastHold
	local moving = opts == nil or opts.Move ~= false
	local state = self._toasts[toast]
	if state ~= nil then
		for _, piece in state.Pieces do
			if piece.DryAt == nil or (piece.DryAt :: number) > now then
				piece.DryAt = now -- the last toast's ink dries now
			end
		end
	end
	local centre, extent = Vector2.zero, Vector2.zero
	if moving then
		if state == nil then
			local made = posed(toast) :: ToastState
			made.Bases = captureBases(toast)
			made.Pieces = {}
			made.Start = now
			made.DryAt = now
			state = made
			self._toasts[toast] = made
		end
		toast.Visible = true
		centre, extent = boxOf(toast)
		extent /= math.max((state :: ToastState).Current, 0.05) -- measured at rest
	else
		centre, extent = restBox(toast)
	end
	local pieces: { Piece } = {}
	if extent.X > 0 and extent.Y > 0 then
		local held: LandOptions = { Flash = true, Size = TOAST.Size, Hold = math.huge, Fade = FADE }
		pieces = self:_lay(toast, centre, extent, SettingsInk.Colors.Green, held, now)
		for _, piece in pieces do
			piece.DryAt = now + seconds -- held while the toast shows, dried with it
		end
		local reach = math.max(extent.X, extent.Y) / 2 * TOAST.Size * 0.5
		self:_spray(centre, reach, TOAST.Drops, SettingsInk.Colors.Green, { Delay = InkSplat.scaled(DROP_LAG) })
	end
	if moving then
		local item = state :: ToastState
		item.Start = now
		item.DryAt = now + seconds
		item.Pieces = pieces
		self:_stepToast(item, now)
	end
end

-- I10: everything dries now (splats, droplets in flight or sitting, the toast) and is gone within `seconds` (default
-- M13's close: SettingsMotion.T.Close.Screen's delay + time); a landing target is put back at rest by then too.
function Ink.Close(self: Ink, seconds: number?)
	if self._destroyed then
		return
	end
	local now = self:_now()
	local within = math.max(if seconds ~= nil then seconds else closeTime(), 1e-3)
	local rate = math.max(InkSplat.dryEnd(self._reduced) / within, 1)
	for _, piece in self._pieces do
		if piece.DryAt == nil or (piece.DryAt :: number) > now then
			piece.DryAt = now
		end
		piece.DryRate = math.max(piece.DryRate or 1, rate)
	end
	for _, droplet in self._drops do
		if droplet.DryAt == nil or (droplet.DryAt :: number) > now then
			droplet.DryAt = now
		end
		droplet.DryRate = math.max(droplet.DryRate or 1, rate)
	end
	for _, state in self._toasts do
		if state.DryAt > now then
			state.DryAt = now
		end
	end
	for _, landing in self._landings do
		landing.StopAt = math.min(landing.StopAt or math.huge, now + within)
	end
end

------------------------------------------------------------------------------------------------------------ stepping
function Ink._stepToast(self: Ink, state: ToastState, now: number): boolean
	local reduced = self._reduced
	local preset = InkSplat.Presets.Splat
	local age = now - state.Start
	local scale = InkSplat.land(age, preset, 1, nil, reduced).Scale
	local turn = if reduced then 0 else TOAST.Turn * (1 - outQuart(math.clamp(age / InkSplat.landEnd(preset), 0, 1)))
	local alpha = math.clamp(age / TOAST.In, 0, 1)
	if now >= state.DryAt then
		local since = now - state.DryAt
		if since >= TOAST.Dry or state.Target.Parent == nil then
			return true
		end
		-- the toast dries at the controls' pace (0.16 s), the kit's Dry curve at 1x
		local dry = InkSplat.dry(since * InkSplat.TimeScale, reduced)
		scale *= dry.Scale
		alpha *= dry.Alpha
	end
	pose(state, scale, turn)
	showBases(state.Bases, alpha)
	return false
end

-- Moves every live splat, droplet, landing and toast to the screen's time `now` (default its Clock); returns
-- whether anything is still live (false at once when nothing is).
function Ink.Step(self: Ink, now: number?): boolean
	if self._destroyed then
		return false
	end
	if now ~= nil then
		self._lastNow = now
		self._lastAt = os.clock()
	end
	local pieces, drops = self._pieces, self._drops
	if #pieces == 0 and #drops == 0 and next(self._landings) == nil and next(self._toasts) == nil then
		return false
	end
	local t = if now ~= nil then now else self:_now()
	local reduced = self._reduced
	local timeScale = InkSplat.TimeScale

	for toast, state in self._toasts do
		if self:_stepToast(state, t) then
			unpose(state)
			showBases(state.Bases, 1)
			toast.Visible = false
			self._toasts[toast] = nil
		end
	end

	for target, landing in self._landings do
		local age = t - landing.Start
		local stop = landing.StopAt
		if age >= InkSplat.landEnd(landing.Preset, reduced) or (stop ~= nil and t >= stop) or target.Parent == nil then
			unpose(landing)
			self._landings[target] = nil
			continue
		end
		local at = InkSplat.land(age, landing.Preset, landing.Sign, nil, reduced)
		pose(landing, at.Scale, at.Rotation) -- scale and turn only: the selected-tab splat never fades
	end

	for index = #pieces, 1, -1 do
		local piece = pieces[index]
		local age = t - piece.Start
		local scale, turn, alpha = 1, 0, 0
		local done = false
		if piece.Burst then
			local at = InkSplat.burst(age, reduced)
			scale, alpha = at.Scale, at.Alpha
			done = age >= InkSplat.burstEnd()
		else
			local at = InkSplat.land(age, piece.Preset, piece.Sign, nil, reduced)
			scale, turn, alpha = at.Scale, at.Rotation, at.Alpha
			local held = InkSplat.landEnd(piece.Preset, reduced) + piece.Hold * timeScale
			if age > held then
				local v = math.min((age - held) / math.max(piece.Fade * timeScale, 1e-3), 1)
				done = v >= 1
				alpha *= 1 - v * v
			end
		end
		local dryAt = piece.DryAt
		if dryAt ~= nil and t >= dryAt then
			local dry, over = dried(t - dryAt, piece.DryRate, reduced)
			scale *= dry.Scale
			alpha *= dry.Alpha
			done = done or over
		end
		if done then
			self:_removePiece(index)
			continue
		end
		local image = piece.Image
		image.Size = UDim2.fromScale(piece.Width * scale, piece.Height * scale)
		image.Rotation = piece.Turn + turn
		image.ImageTransparency = 1 - alpha
	end

	if #drops > 0 then
		local area = self._layer.AbsoluteSize
		local w, h = math.max(area.X, 1), math.max(area.Y, 1)
		for index = #drops, 1, -1 do
			local droplet = drops[index]
			local frame = droplet.Frame
			local dryAt = droplet.DryAt
			local dry: InkSplat.Pose? = nil
			local over = false
			if dryAt ~= nil and t >= dryAt then
				dry, over = dried(t - dryAt, droplet.DryRate, reduced)
			end
			if t >= droplet.Ends or over then
				table.remove(drops, index)
				self:_recycle(frame)
				continue
			end
			local at = InkSplat.drop(t - droplet.Start, droplet.Drop, droplet.Radius, droplet.Options, droplet.Pixel)
			if at == nil then
				frame.Visible = false
				continue
			end
			local alpha, grow = at.Alpha, 1
			if dry ~= nil then
				alpha *= dry.Alpha
				grow = dry.Scale
			end
			frame.Position = UDim2.fromScale((droplet.Centre.X + at.X) / w, (droplet.Centre.Y + at.Y) / h)
			frame.Size = UDim2.fromScale(math.max(1, at.Width * grow) / w, math.max(1, at.Height * grow) / h)
			frame.Rotation = at.Rotation
			frame.BackgroundTransparency = 1 - alpha
			frame.Visible = true
		end
	end
	return self:IsBusy()
end

-- Anything live (a splat, a droplet, a landing, a toast): the screen can stop stepping when this is false.
function Ink.IsBusy(self: Ink): boolean
	return #self._pieces > 0 or #self._drops > 0 or next(self._landings) ~= nil or next(self._toasts) ~= nil
end

function Ink.Count(self: Ink): number
	local count = #self._pieces + #self._drops
	for _ in self._landings do
		count += 1
	end
	for _ in self._toasts do
		count += 1
	end
	return count
end

function Ink.Inspect(self: Ink): { [string]: any }
	local landings, toasts = 0, 0
	for _ in self._landings do
		landings += 1
	end
	for _ in self._toasts do
		toasts += 1
	end
	return {
		Splats = #self._pieces,
		Holders = self._holders,
		Drops = #self._drops,
		Pool = #self._pool,
		Landings = landings,
		Toasts = toasts,
		Size = self._knob,
		Reduced = self._reduced,
		Busy = self:IsBusy(),
	}
end

-- Removes every splat and droplet now and puts landing targets and the toast back as they were.
function Ink.Clear(self: Ink)
	for index = #self._pieces, 1, -1 do
		self:_removePiece(index)
	end
	for _, droplet in self._drops do
		self:_recycle(droplet.Frame)
	end
	table.clear(self._drops)
	for _, landing in self._landings do
		unpose(landing)
	end
	table.clear(self._landings)
	for toast, state in self._toasts do
		unpose(state)
		showBases(state.Bases, 1)
		toast.Visible = false
	end
	table.clear(self._toasts)
end

function Ink.Destroy(self: Ink)
	if self._destroyed then
		return
	end
	self:Clear()
	for _, frame in self._pool do
		frame:Destroy()
	end
	table.clear(self._pool)
	self._destroyed = true
end

SettingsInk.Ink = Ink

return SettingsInk
