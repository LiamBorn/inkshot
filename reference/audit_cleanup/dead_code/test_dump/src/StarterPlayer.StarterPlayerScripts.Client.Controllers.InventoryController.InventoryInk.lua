--!strict
--[[
	InventoryInk — the ink of the FinalInventory screen (reference/final_inventory/PLAN.md §5a, I1-I10), on the game's
	Client.UI.InkSplat kit: its landing / burst curves and presets, its splat art, its droplet curves and graphics tiers.
	The shape of FinalSettings' SettingsInk (UIController.Menus.Model.SettingsInk, live since 2026-11-02). User request
	2026-11-04: "Look at the entire plan and implement it into Studio" (build contract
	reference/final_inventory/build/CONTRACT.md §4.2), with the user's standing rule (Settings 11-02, Missions 11-04): a
	button's splat lands at its LEFT end, ONLY on a click, in the button's OWN colour (CONTENTS #5AB2FF, the amounts
	#49F365, BACK #FF3D5E, the X #F34949, "+" gold / blue). There is no hover / focus call: hover and pad focus never ink.
	The numbers are the preview's (reference/final_inventory/preview/finalinventory.js: makeFx, stayingSplat, inkPic,
	popBtn, buildPop; the videos the user approved), read from InventoryController.InventoryMotion: T.Press (hold 0.35 s,
	dry 0.20 Quad In, 6 drops), T.OpenN (10 drops, held), T.Popup.Flash*, T.Close, T.Leave.SplatDry, T.Arrive, Ink.Size.
	Ink lands at the kit's TimeScale (4); holds and dries run at the controls' pace (real seconds).

	InventoryInk.new(layer, opts?) -> Ink   layer: Board.FlyLayer (droplets fly there, over everything; given a
	                                         ScreenGui, one is made in it). opts, all optional:
	  Size = 0.6       the knob (D18): droplets round(n x (0.5 + 0.5 Size)), x(0.4 + 0.6 Size) big, x Size reach;
	                   the flash (1 + 0.6 Size) x (1 + 0.8 Size) of the Box
	  Tier             () -> "Low" | "Medium" | "High" (default the kit's tier, InkSplat.dropletCount: all / 60 % / none)
	  Pixel            () -> screen px per design px for droplets (default: the layer's height / its DesignHeight
	                   attribute, else 1080; the phone canvas is 507 design px tall)
	  Seed             fixed randomness (specs, previews)
	ink:Press(button, color?, opts?)  I3 / I5 / I6. The button's own Splat child (the template puts it at the LEFT end:
	                   CONTENTS 5.3 px in, the amounts 8.7 px left of the button, BACK 7.5 % in) shows in `color`
	                   (default its own ImageColor3), lands (Stamp: x1.6 -> x0.96 -> x1, turning in), throws Drops
	                   droplets of that colour from its centre, holds Hold s, dries (x0.85 + fade, 0.20 Quad In) and
	                   hides. opts { Drops = 6, Hold = 0.35, Held = false, Splat = GuiObject? }: Held keeps it until
	                   Release; Open1 / Open2 / Open3 default to Held with 10 drops (I6, M9).
	                   A Splat that already shows at rest (the X's) lands again instead (I5: 6 red drops) and stays.
	                   A square button ("+") bursts its Splat (the kit's burst: x0.35 -> x1 -> x1.12, fading).
	                   No Splat child: a splat of the kit's art lands just under the button, at its left end (1.43 x its
	                   height, 7.5 % in, 9 deg; a square: centred, x2.2); nothing on anything taller than 150 design px.
	ink:Stamp(splat, opts?)           I2 / I5: a splat that stays (a card's count splat, the X) shows and lands ITSELF
	                   (Stamp; a UIScale "InkLand" + a Rotation offset, both put back at rest; its transparency stays
	                   the screen's). opts { Drops = 0, Color?, Delay = 0 (real s: it keeps its look until then) }
	ink:OpenFlash(box, plate, face, flash)  I1: flash.Ink1 (plate colour, at +0.02 s) then flash.Ink2 (face colour,
	                   0.05 kit s = 0.20 s later, x0.94, turned 180) land under the Box (Panel preset), (1 + 0.6 Size) x
	                   (1 + 0.8 Size) of it, so their lobes peek out of its edges; they hold 0.25 and fade 0.40 kit s
	                   (1.0 s / 1.6 s), riding the pop-up's own grow (sized in the Flash frame's scale units; when
	                   the Flash frame sits inside the Box, as the template's does, it IS the panel: sized from it)
	ink:Dot(target, color?, drops?, reach?)  I7 / I9: a small plop of ink just under `target` (a count splat, the coin
	                   icon; the kit's Dot preset at its size, peeking out x1.15 as it lands) and 3 droplets from its
	                   centre, `reach` x its longer side out (default 0.35; a target named "Icon" 0.6: the preview's)
	ink:Dry(target, opts?)            I8: a splat dries (x0.85 + fade, 0.30 Quad In) and hides; given the Flash frame
	                   (M8 close), its two splats dry (0.20 Quad In). opts { Time?, Style?, Dir?, To? }
	ink:Release(button, opts?)        a held splat (Open xN) dries now (0.20 Quad In); { Now = true } hides it at once
	ink:Close(seconds?)               I10: click splats, the flash, dots and droplets dry within `seconds` (default
	                   M13's close, 0.45 s; the hand-off passes T.OpenN.HandOff.Time); staying splats settle at rest
	ink:Step(dt) -> busy   ink:IsBusy()   ink:Count()   ink:Inspect()   ink:Clear()   ink:Destroy()
	Deterministic: its clock only moves with Step(dt); nothing here connects to anything, and Step returns at once
	while nothing is live. InventoryMotion.InkFx = false: no ink at all (Stamp only shows the splat at rest).
	Call Step last in the screen's Step, after its fades: the ink owns a Splat's scale / turn while it lands, its
	transparency while it bursts or dries, and Flash.Ink1 / Ink2 entirely. Finished splats are put back as the template
	had them; pooled droplets rest at transparency 1, so a screen fade never records one.
	Owner: inv-ink session (reference/final_inventory/build/ink/CHANGES.md).
]]

local InkSplat = require(script.Parent.Parent.Parent.UI.InkSplat) -- Client.UI
local InventoryMotion = require(script.Parent.InventoryMotion)

type Preset = InkSplat.Preset

export type DrySpec = { Time: number, Style: string, Dir: string, To: number }
export type PressOptions = { Drops: number?, Hold: number?, Held: boolean?, Splat: GuiObject? }
export type StampOptions = { Drops: number?, Color: Color3?, Delay: number? }
export type DryOptions = { Time: number?, Style: string?, Dir: string?, To: number? }
export type ReleaseOptions = { Now: boolean? }
export type Options = { Size: number?, Tier: (() -> string)?, Pixel: (() -> number)?, Seed: number? }

local T = InventoryMotion.T
local C = InventoryMotion.C

local InventoryInk = {}

InventoryInk.Size = InventoryMotion.Ink.Size -- 0.6 (D18: as FinalSettings, Missions and the Shop)
InventoryInk.LayerName = "InventoryInk"
InventoryInk.ScaleName = "InkLand" -- the UIScale a Splat wears while it lands
InventoryInk.SplatName = "Splat" -- a button's own click splat (CONTRACT.md §3)
InventoryInk.Presets = InkSplat.Presets
-- the buttons' own colours (PLAN.md §5a; the user's 11-04 rule)
InventoryInk.Colors = table.freeze({
	Contents = C.Contents,
	Buy = C.Buy,
	Back = C.Back,
	X = C.X,
	Gold = C.Gold,
	Blue = C.Blue,
	Green = C.Green,
	Dark = C.Dark,
})

-- The preview's numbers (finalinventory.js). Kit seconds (x InkSplat.TimeScale) unless named real.
local SPLAT_REACH = 0.32 -- a landing splat throws its droplets from its centre, 0.32 x its longer side out (stayingSplat)
local BURST_SIZE, BURST_REACH = 2.2, 0.55 -- a square button ("+"): x2.2 x its side x the knob (makeFx.press)
local SQUARE = 1.3 -- a button wider than 1.3 x its height is a bar (its splat at the left end), else a square
local FALLBACK_SIZE, FALLBACK_IN, FALLBACK_TURN = 1.43, 0.075, -9 -- BACK's rule (PLAN I3): 1.43 x h, 7.5 % in, 9 deg
local PANEL_HEIGHT = 150 -- design px: a card or a panel never gets a click splat
local DROP_SIZE = 10 -- design px at full size (x 0.6 .. 1.4)
local DROP_HOLD, DROP_FADE, DROP_DRAG, DROP_GRAVITY = 0.6, 0.3, 14, 14 -- 0.25 s in the air + 0.35 .. 0.55 sitting
local DOT_SIZE, DOT_HOLD, DOT_FADE, DOT_REACH, ICON_REACH = 1, 0.15, 0.3, 0.35, 0.6
local DESIGN_HEIGHT = 1080

local function freshPressDry(): DrySpec
	local spec = T.Press.Dry
	return { Time = spec.Time, Style = spec.Style, Dir = spec.Dir, To = 0.85 }
end

local function splatDry(): DrySpec
	local spec = T.Leave.SplatDry
	return { Time = spec.Time, Style = spec.Style, Dir = spec.Dir, To = spec.To or 0.85 }
end

local function flashDry(): DrySpec
	local spec = T.Close.FlashDry
	return { Time = spec.Time, Style = spec.Style, Dir = spec.Dir, To = 1 }
end

-- M13's close: the cards fold (7, 20 ms apart), then everything fades (≈ 0.45 s in all)
local function closeTime(): number
	local fold = T.CloseScreen.CardFold
	return fold.Time + 6 * (fold.Stagger or 0) + T.CloseScreen.AllAfter + T.CloseScreen.All.Time
end

local function inkOn(): boolean
	return (InventoryMotion :: any).InkFx ~= false
end

local function isImage(object: Instance): boolean
	return object:IsA("ImageLabel") or object:IsA("ImageButton")
end

local function setAlpha(object: GuiObject, transparency: number)
	if isImage(object) then
		(object :: any).ImageTransparency = math.clamp(transparency, 0, 1)
	end
end

local function setColor(object: GuiObject, color: Color3?)
	if color ~= nil and isImage(object) then
		(object :: any).ImageColor3 = color
	end
end

local function colorOf(object: GuiObject): Color3?
	if isImage(object) then
		return (object :: any).ImageColor3
	end
	return nil
end

local function dryProgress(spec: DrySpec, since: number): number
	return InventoryMotion.ease(spec :: any, since / math.max(spec.Time, 1e-3))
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

-- a target's box without the UIScale it wears itself (our landing scale, or the screen's own)
local function restBox(target: GuiObject): (Vector2, Vector2)
	local centre, size = boxOf(target)
	local own = target:FindFirstChildWhichIsA("UIScale")
	if own ~= nil and own.Scale > 0.05 then
		size /= own.Scale
	end
	return centre, size
end

------------------------------------------------------------------------------------------------------- posing
-- a Splat landing itself: our UIScale (or its Size, when it already wears someone else's UIScale) + a turn
type Posed = {
	Target: GuiObject,
	Scale: UIScale?,
	BaseSize: UDim2?,
	BaseRotation: number,
	Current: number,
}

local function ownScale(target: GuiObject): UIScale?
	local mine = target:FindFirstChild(InventoryInk.ScaleName)
	if mine ~= nil and mine:IsA("UIScale") then
		return mine
	end
	if target:FindFirstChildWhichIsA("UIScale") ~= nil then
		return nil
	end
	local scale = Instance.new("UIScale")
	scale.Name = InventoryInk.ScaleName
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
		own.Scale = math.max(scale, 0)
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

------------------------------------------------------------------------------------------------------- state
type Holder = { Frame: Frame, Live: number }

-- a splat picture of the kit's art in a holder (a press with no Splat child, a dot)
type Piece = {
	Image: ImageLabel,
	Holder: Holder,
	Preset: Preset,
	Burst: boolean,
	Start: number,
	Sign: number,
	Turn: number,
	HoldUntil: number, -- it starts to dry then (math.huge: until released)
	Dry: DrySpec,
	DryAt: number?,
	Button: GuiObject?, -- the press it answers (Release finds it)
}

-- a template Splat the ink is moving: "Click" / "Burst" (a press: hidden at rest), "Stamp" (stays), "Dry" (hides)
type Mark = {
	Splat: GuiObject,
	Posed: Posed,
	Kind: string,
	Preset: Preset,
	Sign: number,
	Start: number,
	HoldUntil: number,
	Dry: DrySpec,
	DryAt: number?,
	StopAt: number?,
	Button: GuiObject?,
	Base: number, -- its transparency at rest
	Color: Color3?, -- its colour at rest (put back after a press)
	Shown: boolean,
}

type Look = { Transparency: number, Color: Color3? }

type FlashPart = { Image: ImageLabel, Start: number, Width: number, Height: number, Done: boolean }

type FlashState = { Frame: GuiObject, Parts: { FlashPart }, DryAt: number?, Dry: DrySpec }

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

local Ink = {}
Ink.__index = Ink

type InkFields = {
	_layer: GuiObject,
	_knob: number,
	_tier: (() -> string)?,
	_pixel: (() -> number)?,
	_t: number,
	_random: Random,
	_pieces: { Piece },
	_drops: { Droplet },
	_pool: { Frame },
	_marks: { [GuiObject]: Mark },
	_looks: { [GuiObject]: Look },
	_flash: FlashState?,
	_made: { ImageLabel },
	_holders: number,
	_destroyed: boolean,
}

export type Ink = typeof(setmetatable({} :: InkFields, Ink))

-- The overlay the droplets fly in when no FlyLayer is given: a full-size, see-through, non-archivable frame.
function InventoryInk.layer(parent: Instance, zIndex: number?): Frame
	return InkSplat.layer(parent, InventoryInk.LayerName, zIndex or 100)
end

function InventoryInk.new(layer: Instance, opts: Options?): Ink
	local o: Options = opts or {}
	local overlay: GuiObject = if layer:IsA("GuiObject") then layer :: any else InventoryInk.layer(layer)
	local fields: InkFields = {
		_layer = overlay,
		_knob = o.Size or InventoryInk.Size,
		_tier = o.Tier,
		_pixel = o.Pixel,
		_t = 0,
		_random = if o.Seed ~= nil then Random.new(o.Seed) else Random.new(),
		_pieces = {},
		_drops = {},
		_pool = {},
		_marks = {},
		_looks = setmetatable({}, { __mode = "k" }) :: any,
		_flash = nil,
		_made = {},
		_holders = 0,
		_destroyed = false,
	}
	return setmetatable(fields, Ink)
end

------------------------------------------------------------------------------------------------------- helpers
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
	local design = self._layer:GetAttribute("DesignHeight")
	local height = if type(design) == "number" and design > 0 then design else DESIGN_HEIGHT
	return math.max(self._layer.AbsoluteSize.Y, 1) / height
end

function Ink._sign(self: Ink): number
	return if self._random:NextNumber() < 0.5 then -1 else 1
end

-- A Splat's look at rest, read the first time the ink touches it (a value read mid-fade is ignored: splats are solid
-- ink; the attribute InkTransparency overrides).
function Ink._look(self: Ink, splat: GuiObject): Look
	local look = self._looks[splat]
	if look == nil then
		local attr = splat:GetAttribute("InkTransparency")
		local now = if isImage(splat) then (splat :: any).ImageTransparency :: number else 0
		look = {
			Transparency = if type(attr) == "number" then attr elseif now < 0.5 then now else 0,
			Color = colorOf(splat),
		}
		self._looks[splat] = look
	end
	return look :: Look
end

function Ink._mark(self: Ink, splat: GuiObject): Mark
	local mark = self._marks[splat]
	if mark ~= nil then
		return mark
	end
	local look = self:_look(splat)
	local made: Mark = {
		Splat = splat,
		Posed = posed(splat),
		Kind = "Stamp",
		Preset = InkSplat.Presets.Stamp,
		Sign = 1,
		Start = -math.huge,
		HoldUntil = math.huge,
		Dry = freshPressDry(),
		DryAt = nil,
		StopAt = nil,
		Button = nil,
		Base = look.Transparency,
		Color = look.Color,
		Shown = splat.Visible,
	}
	self._marks[splat] = made
	return made
end

-- Puts a Splat back as the template had it: a press's or a dried splat hidden, a stamped one shown at rest.
function Ink._finish(self: Ink, mark: Mark)
	local splat = mark.Splat
	if splat.Parent ~= nil then
		unpose(mark.Posed)
		if mark.Kind == "Stamp" then
			splat.Visible = true
		else
			setAlpha(splat, mark.Base)
			if mark.Kind ~= "Dry" then
				setColor(splat, mark.Color)
			end
			splat.Visible = false
		end
	end
	if self._marks[splat] == mark then
		self._marks[splat] = nil
	end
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

function Ink._piece(self: Ink, holder: Holder, piece: { [string]: any }): Piece
	local art = InkSplat.Art.Splats
	local random = self._random
	local image = Instance.new("ImageLabel")
	image.Name = "Ink"
	image.Archivable = false
	image.BackgroundTransparency = 1
	image.BorderSizePixel = 0
	image.AnchorPoint = Vector2.new(0.5, 0.5)
	image.Position = UDim2.fromScale(0.5, 0.5)
	image.Size = UDim2.fromScale(1, 1)
	image.Image = art[random:NextInteger(1, #art)]
	image.ImageColor3 = piece.Color
	image.ImageTransparency = 1
	image.ScaleType = Enum.ScaleType.Stretch
	image.ZIndex = 2
	image.Active = false
	image.Selectable = false
	image.Rotation = piece.Turn
	image.Parent = holder.Frame
	holder.Live += 1
	local made: Piece = {
		Image = image,
		Holder = holder,
		Preset = piece.Preset,
		Burst = piece.Burst == true,
		Start = piece.Start,
		Sign = self:_sign(),
		Turn = piece.Turn,
		HoldUntil = piece.HoldUntil,
		Dry = piece.Dry,
		DryAt = nil,
		Button = piece.Button,
	}
	table.insert(self._pieces, made)
	return made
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

-- Droplets the way the preview throws them: from 0.9 of `radius` x the knob round `centre` (absolute px), `full` of
-- them at full size (the knob throws round(n x (0.5 + 0.5 Size)), at least 2; the graphics tier trims that).
function Ink._spray(self: Ink, centre: Vector2, radius: number, full: number?, color: Color3, delay: number?)
	local n = full or 0
	if self._destroyed or n <= 0 then
		return
	end
	local knob = self._knob
	local count = self:_count(math.max(2, math.floor(n * (0.5 + 0.5 * knob) + 0.5)))
	if count <= 0 then
		return
	end
	local layer = self._layer
	local area = layer.AbsoluteSize
	if area.X <= 0 or area.Y <= 0 then
		return
	end
	local size = DROP_SIZE * (0.4 + 0.6 * knob)
	local options: InkSplat.SprayOptions = {
		Start = 0.9,
		Distance = { 0.15, 0.6 },
		Size = { size * 0.6, size * 1.4 },
		Hold = DROP_HOLD,
		Fade = DROP_FADE,
		Drag = DROP_DRAG,
		Gravity = DROP_GRAVITY,
	}
	local pixel = self:_pixelNow()
	local start = self._t + math.max(delay or 0, 0)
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

------------------------------------------------------------------------------------------------------- moments
-- I3 / I5 / I6: a click lands the button's own splat at its left end, in its own colour (the module's header).
function Ink.Press(self: Ink, button: GuiObject, color: Color3?, opts: PressOptions?)
	if self._destroyed or not inkOn() or typeof(button) ~= "Instance" or not button:IsA("GuiObject") then
		return
	end
	local o: PressOptions = opts or {}
	local openN = string.match(button.Name, "^Open%d+$") ~= nil
	local held = if o.Held ~= nil then o.Held else openN
	local drops = o.Drops or (if openN then T.OpenN.Drops else T.Press.Drops)
	local hold = o.Hold or T.Press.Hold
	local extent = button.AbsoluteSize
	local square = extent.Y > 0 and extent.X / extent.Y < SQUARE
	local found = o.Splat or button:FindFirstChild(InventoryInk.SplatName)
	if found ~= nil and found:IsA("GuiObject") then
		local splat = found :: GuiObject
		local mark = self._marks[splat]
		if splat.Visible and (mark == nil or mark.Kind == "Stamp") then
			-- I5: a splat that shows at rest (the X's) lands again with its droplets, and stays
			self:Stamp(splat, { Drops = drops, Color = color })
			return
		end
		self:_click(button, splat, color, square, held, hold, drops)
		return
	end
	self:_fallback(button, color, square, held, hold, drops)
end

function Ink._click(self: Ink, button: GuiObject, splat: GuiObject, color: Color3?, burst: boolean, held: boolean, hold: number, drops: number)
	local mark = self:_mark(splat)
	local now = self._t
	mark.Kind = if burst then "Burst" else "Click"
	mark.Preset = InkSplat.Presets.Stamp
	mark.Sign = self:_sign()
	mark.Start = now
	mark.HoldUntil = if held or burst then math.huge else now + hold -- a burst fades by itself (the preview's press)
	mark.Dry = freshPressDry()
	mark.DryAt = nil
	mark.StopAt = nil
	mark.Button = button
	setColor(splat, color)
	splat.Visible = true
	mark.Shown = true
	if burst then
		setAlpha(splat, 1) -- the burst fades it in on the first Step
		pose(mark.Posed, InkSplat.burst(0).Scale, 0)
	else
		setAlpha(splat, mark.Base)
		local first = InkSplat.land(0, mark.Preset, mark.Sign)
		pose(mark.Posed, first.Scale, first.Rotation)
	end
	local ink = color or colorOf(splat) or C.Green
	if burst then
		local _, side = boxOf(button)
		self:_spray(select(1, boxOf(button)), math.max(side.X, side.Y) / 2 * BURST_SIZE * BURST_REACH, drops, ink, 0)
	else
		local centre, size = restBox(splat)
		if size.X > 0 and size.Y > 0 then
			self:_spray(centre, math.max(size.X, size.Y) * SPLAT_REACH, drops, ink, 0)
		end
	end
end

-- A button with no Splat child: a splat of the kit's art just under it (a bar: at its left end; a square: centred).
function Ink._fallback(self: Ink, button: GuiObject, color: Color3?, square: boolean, held: boolean, hold: number, drops: number)
	local centre, extent = boxOf(button)
	if extent.X <= 0 or extent.Y <= 0 or extent.Y / self:_pixelNow() > PANEL_HEIGHT then
		return
	end
	local ink = color or C.Green
	local now = self._t
	local box: Vector2
	local at: Vector2
	if square then
		local side = BURST_SIZE * self._knob * math.max(extent.X, extent.Y)
		box, at = Vector2.new(side, side), centre
	else
		local side = FALLBACK_SIZE * (self._knob / InventoryInk.Size) * extent.Y
		box = Vector2.new(side, side)
		at = Vector2.new(centre.X - extent.X / 2 + FALLBACK_IN * extent.Y, centre.Y)
	end
	local holder = self:_holder(button, at, box)
	if holder == nil then
		return
	end
	self:_piece(holder, {
		Color = ink,
		Preset = InkSplat.Presets.Stamp,
		Burst = square,
		Start = now,
		Turn = if square then self._random:NextNumber() * 360 else FALLBACK_TURN,
		HoldUntil = if square then math.huge elseif held then math.huge else now + hold,
		Dry = freshPressDry(),
		Button = button,
	})
	local reach = if square then math.max(extent.X, extent.Y) / 2 * BURST_SIZE * BURST_REACH else box.X * SPLAT_REACH
	self:_spray(at, reach, drops, ink, 0)
end

-- I2 / I5: a splat that stays (a count splat, the X) shows and lands itself. A new call restarts a running landing.
function Ink.Stamp(self: Ink, splat: GuiObject, opts: StampOptions?)
	if self._destroyed or typeof(splat) ~= "Instance" or not splat:IsA("GuiObject") then
		return
	end
	local o: StampOptions = opts or {}
	if not inkOn() then
		setColor(splat, o.Color)
		splat.Visible = true -- no ink: it simply shows, at rest
		return
	end
	local mark = self:_mark(splat)
	local wasDrying = mark.Kind ~= "Stamp" and mark.DryAt ~= nil
	local delay = math.max(o.Delay or 0, 0)
	mark.Kind = "Stamp"
	mark.Preset = InkSplat.Presets.Stamp
	mark.Sign = self:_sign()
	mark.Start = self._t + delay
	mark.HoldUntil = math.huge
	mark.DryAt = nil
	mark.StopAt = nil
	mark.Button = nil
	if wasDrying then
		setAlpha(splat, mark.Base) -- it was drying: its look comes back (otherwise the screen owns its transparency)
	end
	setColor(splat, o.Color)
	if delay <= 0 then
		splat.Visible = true
		mark.Shown = true
		local first = InkSplat.land(0, mark.Preset, mark.Sign)
		pose(mark.Posed, first.Scale, first.Rotation)
	else
		mark.Shown = false -- it keeps its look (shown or hidden) through the delay
	end
	local drops = o.Drops or 0
	if drops > 0 then
		local centre, size = restBox(splat)
		if size.X > 0 and size.Y > 0 then
			self:_spray(centre, math.max(size.X, size.Y) * SPLAT_REACH, drops, o.Color or colorOf(splat) or C.Green, delay)
		end
	end
end

-- I1: two splats in the crate's colours land under the Box, their lobes peeking out of its edges (the header).
function Ink.OpenFlash(self: Ink, box: GuiObject, plate: Color3, face: Color3, flash: GuiObject)
	if self._destroyed or not inkOn() then
		return
	end
	if typeof(box) ~= "Instance" or not box:IsA("GuiObject") or typeof(flash) ~= "Instance" or not flash:IsA("GuiObject") then
		return
	end
	local boxCentre, boxSize = boxOf(box)
	local origin, area = flash.AbsolutePosition, flash.AbsoluteSize
	if boxSize.X <= 0 or boxSize.Y <= 0 or area.X <= 0 or area.Y <= 0 then
		return -- not drawn
	end
	if area.X <= boxSize.X + 0.5 and area.Y <= boxSize.Y + 0.5 then
		-- the template's Flash frame is the dark panel itself (the Box picture adds its baked shadow round it):
		-- the preview sizes the flash from the panel
		boxCentre, boxSize = origin + area / 2, area
	end
	local spec = T.Popup
	local w = (1 + spec.FlashW * self._knob) * boxSize.X / area.X
	local h = (1 + spec.FlashH * self._knob) * boxSize.Y / area.Y
	local cx = (boxCentre.X - origin.X) / area.X
	local cy = (boxCentre.Y - origin.Y) / area.Y
	local old = self._flash
	if old ~= nil then
		for _, part in old.Parts do
			part.Image.Visible = false
		end
	end
	local start = self._t + spec.FlashDelay
	local parts: { FlashPart } = {}
	local looks = {
		{ Name = "Ink1", Color = plate, Share = 1, Turn = 0, Art = 2, Z = 1 },
		{ Name = "Ink2", Color = face, Share = spec.FlashInner, Turn = 180, Art = 4, Z = 2 },
	}
	for index, look in looks do
		local found = flash:FindFirstChild(look.Name)
		local image: ImageLabel
		if found ~= nil and found:IsA("ImageLabel") then
			image = found
		else
			image = Instance.new("ImageLabel")
			image.Name = look.Name
			image.Archivable = false
			image.BackgroundTransparency = 1
			image.BorderSizePixel = 0
			image.ScaleType = Enum.ScaleType.Stretch
			image.ZIndex = look.Z
			image.Active = false
			image.Selectable = false
			image.Image = InkSplat.Art.Splats[look.Art]
			image.Parent = flash
			table.insert(self._made, image)
		end
		if image.Image == "" then
			image.Image = InkSplat.Art.Splats[look.Art]
		end
		image.AnchorPoint = Vector2.new(0.5, 0.5)
		image.Position = UDim2.fromScale(cx, cy)
		image.Rotation = look.Turn
		image.ImageColor3 = look.Color
		image.ImageTransparency = 1
		image.Visible = false
		image.Size = UDim2.fromScale(w * look.Share * InkSplat.Presets.Panel.From, h * look.Share * InkSplat.Presets.Panel.From)
		table.insert(parts, {
			Image = image,
			Start = start + (index - 1) * InkSplat.scaled(spec.FlashGap),
			Width = w * look.Share,
			Height = h * look.Share,
			Done = false,
		})
	end
	local ink1, ink2 = parts[1].Image, parts[2].Image
	if ink2.ZIndex <= ink1.ZIndex then
		ink2.ZIndex = ink1.ZIndex + 1 -- the face colour lands over the plate colour
	end
	self._flash = { Frame = flash, Parts = parts, DryAt = nil, Dry = flashDry() }
end

-- I7 / I9: a small plop just under `target` and a few droplets from its centre.
function Ink.Dot(self: Ink, target: GuiObject, color: Color3?, drops: number?, reach: number?)
	if self._destroyed or not inkOn() or typeof(target) ~= "Instance" or not target:IsA("GuiObject") then
		return
	end
	local centre, extent = restBox(target)
	if extent.X <= 0 or extent.Y <= 0 then
		return
	end
	local ink = color or C.Green
	local now = self._t
	local side = DOT_SIZE * (self._knob / InventoryInk.Size) * math.max(extent.X, extent.Y)
	local holder = self:_holder(target, centre, Vector2.new(side, side))
	if holder ~= nil then
		local dot = InkSplat.Presets.Dot
		self:_piece(holder, {
			Color = ink,
			Preset = dot,
			Burst = false,
			Start = now,
			Turn = self._random:NextNumber() * 360,
			HoldUntil = now + InkSplat.landEnd(dot) + InkSplat.scaled(DOT_HOLD),
			Dry = { Time = InkSplat.scaled(DOT_FADE), Style = "Quad", Dir = "In", To = 1 },
			Button = nil,
		})
	end
	local k = reach or (if target.Name == "Icon" then ICON_REACH else DOT_REACH)
	self:_spray(centre, math.max(extent.X, extent.Y) * k, drops or T.Arrive.Drops, ink, 0)
end

-- I8 (a count splat dries and hides) / M8 (the Flash frame: the pop-up's two splats dry).
function Ink.Dry(self: Ink, target: GuiObject, opts: DryOptions?)
	if self._destroyed or typeof(target) ~= "Instance" or not target:IsA("GuiObject") then
		return
	end
	local o: DryOptions = opts or {}
	local flash = self._flash
	if flash ~= nil and (flash.Frame == target or target.Parent == flash.Frame) then
		local base = flashDry()
		flash.Dry = { Time = o.Time or base.Time, Style = o.Style or base.Style, Dir = o.Dir or base.Dir, To = o.To or base.To }
		if flash.DryAt == nil or (flash.DryAt :: number) > self._t then
			flash.DryAt = self._t
		end
		return
	end
	if not inkOn() or not target.Visible then
		return -- no ink: the screen's own fade takes it
	end
	local mark = self:_mark(target)
	local base = splatDry()
	mark.Dry = { Time = o.Time or base.Time, Style = o.Style or base.Style, Dir = o.Dir or base.Dir, To = o.To or base.To }
	if mark.Kind == "Stamp" and (mark.StopAt ~= nil or self._t >= mark.Start + InkSplat.landEnd(mark.Preset)) then
		mark.Start = -math.huge -- at rest: no landing to finish
	end
	mark.Kind = "Dry"
	mark.HoldUntil = self._t
	mark.DryAt = self._t
	mark.Shown = true
end

-- A held press (Open xN) dries now (0.20 Quad In); { Now = true } puts it back at once.
function Ink.Release(self: Ink, button: GuiObject, opts: ReleaseOptions?)
	if self._destroyed then
		return
	end
	local now = self._t
	local instant = opts ~= nil and opts.Now == true
	local done: { Mark } = {}
	for _, mark in self._marks do
		if mark.Button == button and (mark.Kind == "Click" or mark.Kind == "Burst") then
			if instant then
				table.insert(done, mark)
			elseif mark.DryAt == nil or (mark.DryAt :: number) > now then
				mark.HoldUntil = now
				mark.DryAt = now
				mark.Dry = freshPressDry()
			end
		end
	end
	for _, mark in done do
		self:_finish(mark)
	end
	for index = #self._pieces, 1, -1 do
		local piece = self._pieces[index]
		if piece.Button == button then
			if instant then
				self:_removePiece(index)
			elseif piece.DryAt == nil or (piece.DryAt :: number) > now then
				piece.HoldUntil = now
				piece.DryAt = now
				piece.Dry = freshPressDry()
			end
		end
	end
end

-- I10: everything that isn't part of the design dries within `seconds` (a staying splat settles at rest by then).
function Ink.Close(self: Ink, seconds: number?)
	if self._destroyed then
		return
	end
	local now = self._t
	local within = math.max(if seconds ~= nil then seconds else closeTime(), 1e-3)
	local function soon(item: { DryAt: number?, Dry: DrySpec, HoldUntil: number })
		local at = item.DryAt
		if at == nil or at > now then
			item.HoldUntil = now
			item.DryAt = now
			item.Dry = { Time = within, Style = "Quad", Dir = "In", To = item.Dry.To }
		elseif at + item.Dry.Time > now + within then
			item.Dry = { Time = now + within - at, Style = item.Dry.Style, Dir = item.Dry.Dir, To = item.Dry.To }
		end
	end
	for _, mark in self._marks do
		if mark.Kind == "Stamp" then
			mark.StopAt = math.min(mark.StopAt or math.huge, now + within)
		else
			soon(mark :: any)
		end
	end
	for _, piece in self._pieces do
		soon(piece :: any)
	end
	local flash = self._flash
	if flash ~= nil then
		local state = { DryAt = flash.DryAt, Dry = flash.Dry, HoldUntil = 0 }
		soon(state)
		flash.DryAt, flash.Dry = state.DryAt, state.Dry
	end
	local rate = math.max(InkSplat.dryEnd() / within, 1)
	for _, droplet in self._drops do
		if droplet.DryAt == nil or (droplet.DryAt :: number) > now then
			droplet.DryAt = now
		end
		droplet.DryRate = math.max(droplet.DryRate or 1, rate)
	end
end

------------------------------------------------------------------------------------------------------- stepping
function Ink._stepMarks(self: Ink, t: number)
	local finished: { Mark } = {}
	for splat, mark in self._marks do
		if splat.Parent == nil then
			table.insert(finished, mark)
			continue
		end
		if t < mark.Start and mark.DryAt == nil then
			continue -- waiting through a delay, in its own look
		end
		if not mark.Shown then
			splat.Visible = true
			mark.Shown = true
		end
		local age = t - mark.Start
		local scale, turn = 1, 0
		local alpha: number? = nil
		local done = false
		if mark.Kind == "Burst" then
			local at = InkSplat.burst(age)
			scale, alpha = at.Scale, at.Alpha
			done = age >= InkSplat.burstEnd()
		elseif age < InkSplat.landEnd(mark.Preset) and (mark.StopAt == nil or t < (mark.StopAt :: number)) then
			local at = InkSplat.land(age, mark.Preset, mark.Sign)
			scale, turn = at.Scale, at.Rotation
		elseif mark.Kind == "Stamp" then
			done = true -- at rest: it stays as the template has it
		end
		if mark.DryAt == nil and t >= mark.HoldUntil then
			mark.DryAt = mark.HoldUntil
		end
		local dryAt = mark.DryAt
		if dryAt ~= nil and t >= dryAt then
			local u = dryProgress(mark.Dry, t - dryAt)
			scale *= 1 - (1 - mark.Dry.To) * u
			alpha = (alpha or 1) * (1 - u)
			done = done or u >= 1
		end
		if done then
			table.insert(finished, mark)
			continue
		end
		pose(mark.Posed, scale, turn)
		if alpha ~= nil then
			setAlpha(splat, mark.Base + (1 - mark.Base) * (1 - (alpha :: number)))
		end
	end
	for _, mark in finished do
		self:_finish(mark)
	end
end

function Ink._stepFlash(self: Ink, t: number)
	local flash = self._flash
	if flash == nil then
		return
	end
	local spec = T.Popup
	local panel = InkSplat.Presets.Panel
	local rest = InkSplat.landEnd(panel)
	local hold, fade = InkSplat.scaled(spec.FlashHold), InkSplat.scaled(spec.FlashFade)
	local live = false
	for _, part in flash.Parts do
		if part.Done then
			continue
		end
		local image = part.Image
		if image.Parent == nil then
			part.Done = true
			continue
		end
		local age = t - part.Start
		local dryAt = flash.DryAt
		if age < 0 then
			if dryAt ~= nil and t >= dryAt then
				part.Done = true -- dried before it landed
				image.Visible = false
			else
				live = true
			end
			continue
		end
		local at = InkSplat.land(age, panel, 1)
		local scale, alpha = at.Scale, at.Alpha
		local done = false
		if age > rest + hold then
			local v = math.min((age - rest - hold) / math.max(fade, 1e-3), 1)
			alpha *= 1 - v * v
			done = v >= 1
		end
		if dryAt ~= nil and t >= dryAt then
			local u = dryProgress(flash.Dry, t - dryAt)
			scale *= 1 - (1 - flash.Dry.To) * u
			alpha *= 1 - u
			done = done or u >= 1
		end
		if done then
			part.Done = true
			image.Visible = false
			image.ImageTransparency = 1
			continue
		end
		live = true
		image.Visible = true
		image.Size = UDim2.fromScale(part.Width * scale, part.Height * scale)
		image.ImageTransparency = 1 - alpha
	end
	if not live then
		self._flash = nil
	end
end

function Ink._stepPieces(self: Ink, t: number)
	local pieces = self._pieces
	for index = #pieces, 1, -1 do
		local piece = pieces[index]
		if piece.Holder.Frame.Parent == nil then
			self:_removePiece(index)
			continue
		end
		local age = t - piece.Start
		local scale, turn, alpha = 1, 0, 0
		local done = false
		if piece.Burst then
			local at = InkSplat.burst(age)
			scale, alpha = at.Scale, at.Alpha
			done = age >= InkSplat.burstEnd()
		else
			local at = InkSplat.land(age, piece.Preset, piece.Sign)
			scale, turn, alpha = at.Scale, at.Rotation, at.Alpha
		end
		if piece.DryAt == nil and t >= piece.HoldUntil then
			piece.DryAt = piece.HoldUntil
		end
		local dryAt = piece.DryAt
		if dryAt ~= nil and t >= dryAt then
			local u = dryProgress(piece.Dry, t - dryAt)
			scale *= 1 - (1 - piece.Dry.To) * u
			alpha *= 1 - u
			done = done or u >= 1
		end
		if done then
			self:_removePiece(index)
			continue
		end
		local image = piece.Image
		image.Size = UDim2.fromScale(scale, scale)
		image.Rotation = piece.Turn + turn
		image.ImageTransparency = 1 - alpha
	end
end

function Ink._stepDrops(self: Ink, t: number)
	local drops = self._drops
	if #drops == 0 then
		return
	end
	local area = self._layer.AbsoluteSize
	local w, h = math.max(area.X, 1), math.max(area.Y, 1)
	for index = #drops, 1, -1 do
		local droplet = drops[index]
		local frame = droplet.Frame
		local dryAt = droplet.DryAt
		local dry: InkSplat.Pose? = nil
		local over = false
		if dryAt ~= nil and t >= dryAt then
			local k = droplet.DryRate or 1
			local since = (t - dryAt) * k
			dry = InkSplat.dry(since)
			over = since >= InkSplat.dryEnd()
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

-- Moves everything live `dt` seconds on; returns whether anything is still live (false at once when nothing is).
function Ink.Step(self: Ink, dt: number?): boolean
	if self._destroyed or not self:IsBusy() then
		return false
	end
	self._t += math.max(dt or 0, 0)
	local t = self._t
	self:_stepMarks(t)
	self:_stepFlash(t)
	self:_stepPieces(t)
	self:_stepDrops(t)
	return self:IsBusy()
end

-- Anything live (a splat moving, a held splat, the flash, a droplet): the screen can stop stepping when false.
function Ink.IsBusy(self: Ink): boolean
	return #self._pieces > 0 or #self._drops > 0 or next(self._marks) ~= nil or self._flash ~= nil
end

function Ink.Count(self: Ink): number
	local count = #self._pieces + #self._drops
	for _ in self._marks do
		count += 1
	end
	local flash = self._flash
	if flash ~= nil then
		for _, part in flash.Parts do
			if not part.Done then
				count += 1
			end
		end
	end
	return count
end

function Ink.Inspect(self: Ink): { [string]: any }
	local kinds = { Click = 0, Burst = 0, Stamp = 0, Dry = 0 }
	local held = 0
	for _, mark in self._marks do
		kinds[mark.Kind] = (kinds[mark.Kind] or 0) + 1
		if mark.HoldUntil == math.huge and mark.DryAt == nil and (mark.Kind == "Click" or mark.Kind == "Burst") then
			held += 1
		end
	end
	for _, piece in self._pieces do
		if piece.HoldUntil == math.huge and piece.DryAt == nil and not piece.Burst then
			held += 1
		end
	end
	local flash = self._flash
	return {
		Clock = self._t,
		Splats = #self._pieces,
		Holders = self._holders,
		Drops = #self._drops,
		Pool = #self._pool,
		Clicks = kinds.Click + kinds.Burst,
		Stamps = kinds.Stamp,
		Dries = kinds.Dry,
		Held = held,
		Flash = flash ~= nil,
		Size = self._knob,
		InkFx = inkOn(),
		Busy = self:IsBusy(),
	}
end

-- Removes every splat and droplet now and puts the template's splats back as they were.
function Ink.Clear(self: Ink)
	for index = #self._pieces, 1, -1 do
		self:_removePiece(index)
	end
	for _, droplet in self._drops do
		self:_recycle(droplet.Frame)
	end
	table.clear(self._drops)
	local marks: { Mark } = {}
	for _, mark in self._marks do
		table.insert(marks, mark)
	end
	for _, mark in marks do
		self:_finish(mark)
	end
	table.clear(self._marks)
	local flash = self._flash
	if flash ~= nil then
		for _, part in flash.Parts do
			part.Image.Visible = false
			part.Image.ImageTransparency = 1
		end
		self._flash = nil
	end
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
	for _, image in self._made do
		image:Destroy()
	end
	table.clear(self._made)
	self._destroyed = true
end

InventoryInk.Ink = Ink

return InventoryInk
