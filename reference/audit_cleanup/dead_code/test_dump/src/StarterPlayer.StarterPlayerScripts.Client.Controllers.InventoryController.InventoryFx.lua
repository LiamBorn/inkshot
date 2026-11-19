--!strict
--[[
	InventoryFx — the FinalInventory screen's other effects (reference/final_inventory/PLAN.md §5b E3, E5, E6, E7, E11
	and the "+" / SHOP "Soon!"), Step-driven so specs can sample any instant. User request 2026-11-04: "Look at the
	entire plan and implement it into Studio" (build contract reference/final_inventory/build/CONTRACT.md §4.3). The
	numbers are InventoryController.InventoryMotion's (the preview's, reference/final_inventory/preview/
	finalinventory.js: node.popIt, buildCard / popBtn rolls, the coin count-up, the spinner), the deny shake is
	MinimalKit's K9 shape on T.Deny, and "Soon!" is the lobby's SoonBubble look (Client.UI.SoonBubble: its colours,
	sizes, landing and shake), stepped here on this module's own clock.

	InventoryFx.new(opts?) -> fx   opts, all optional:
	  Layer        GuiObject: where a "Soon!" bubble lands (Board.FlyLayer); default the button's ScreenGui
	  Pixel        () -> screen px per design px (default: Layer's height / its DesignHeight attribute, else 1080;
	               without a Layer, the target's ScreenGui height / 1080)
	  Format       (number) -> string for CountUp (default commas: 136,211)
	fx:Bump(obj, peak?, time?)      E3: 1 -> peak -> 1 (sin(pi q), q = Quad Out over time; default T.Pop 1.08, 0.22 s)
	                                on a UIScale "FxBump" (or its Size when it already wears a UIScale), put back
	fx:Deny(target)                 E5: target.Position shakes +-7 design px on X (3 swings, 0.25 s, dying out) and its
	                                Art (or its own image) flicks grey (#9a9a9a) and back over 0.15 s; all put back
	fx:Roll(holder, fromText, toText, opts?)  E6: the label (holder itself, or holder's child "Label") gets toText at
	                                once and hides; two runtime copies in a clipping frame at its box roll (the old one
	                                up and out, the new one in, 0.18 Cubic Out, 20 / 22 design px), then it shows
	                                again (0.20 s). opts { Rise = design px }
	fx:CountUp(label, from, to, opts?)  E7: label.Text counts from -> to (0.60 Cubic Out), the number bumps x1.08 and
	                                opts.Icon x1.18, twice (0.16 Quad Out, again at +0.45). opts { Icon?, Format?,
	                                Bump = true }; a new count on a counting label starts from what it shows
	fx:Gain(label, text)            E7: the template's hidden "+N" label shows `text`, rises 22 design px over 0.9 s
	                                (fast in, out after 60 %), then hides; its position and look are put back
	fx:Spin(spinner, on, opts?)     E11: on = +0.06 the ring fades in (0.12 Quad Out) and turns 540 deg/s while its
	                                button's label (the spinner's sibling "Label", opts.Label, false = none) fades out;
	                                off = the ring fades out and the label back (0.12), then the ring hides
	fx:Soon(button, opts?)          "+" / SHOP: the button shakes (+-10 deg, 0.45 s) and a "Soon!" ink bubble lands
	                                by it, holds, and dries 1.35 s after. opts { Text = "Soon!", Side = "Above" |
	                                "Below" | "Right" | "Left" (default Below for a button in the top 22 %: the coin /
	                                gem bars), Shake = true }. Pressing again restarts it
	fx:Step(dt) -> busy   fx:IsBusy()   fx:Count()   fx:Inspect()   fx:Clear()   fx:Destroy()
	Deterministic: the clock only moves with Step(dt); nothing here connects to anything (no tweens, no RenderStepped;
	curves through InventoryMotion.ease), and Step returns at once while nothing is live. Runtime parts are
	non-archivable. Reduce Motion is ignored game-wide (the user's own Player has it on): there is no reduced branch.
	Owner: inv-ink session (reference/final_inventory/build/ink/CHANGES.md).
]]

local TextService = game:GetService("TextService")

local InkSplat = require(script.Parent.Parent.Parent.UI.InkSplat) -- Client.UI
local InventoryMotion = require(script.Parent.InventoryMotion)

-- the lobby's "Soon!" look (Client.UI.SoonBubble); its numbers are read once, with today's values as the fallback
local Soon: { [string]: any } = {}
do
	local ok, module = pcall(function(): any
		return require(script.Parent.Parent.Parent.UI.SoonBubble) :: any
	end)
	if ok and type(module) == "table" then
		Soon = module
	end
end
local function soon(key: string, fallback: any): any
	local value = Soon[key]
	if value == nil then
		return fallback
	end
	return value
end

local T = InventoryMotion.T
local C = InventoryMotion.C

export type Options = { Layer: GuiObject?, Pixel: (() -> number)?, Format: ((number) -> string)? }
export type RollOptions = { Rise: number? }
export type CountOptions = { Icon: GuiObject?, Format: ((number) -> string)?, Bump: boolean? }
export type SpinOptions = { Label: (TextLabel | boolean)? }
export type SoonOptions = { Text: string?, Side: string?, Shake: boolean? }

local InventoryFx = {}

InventoryFx.ScaleName = "FxBump" -- the UIScale a bump wears
InventoryFx.RollName = "FxRoll" -- the runtime clipping frame of a roll
InventoryFx.BubbleName = "SoonBubble"
InventoryFx.TopShare = 0.22 -- a button whose top is in the layer's top 22 % gets its "Soon!" below it

local SOON = {
	Text = soon("Text", "Soon!") :: string,
	ShakeTime = soon("ShakeTime", 0.45) :: number,
	ShakeDegrees = soon("ShakeDegrees", 10) :: number,
	ShakeHz = soon("ShakeHz", 14) :: number,
	Hold = soon("Hold", 1.35) :: number,
	LandScale = soon("LandScale", 2.4) :: number,
	DryScale = soon("DryScale", 2.2) :: number,
	Rise = soon("Rise", 10) :: number,
	TextSize = soon("TextSize", 26) :: number,
	PadX = soon("PadX", 14) :: number,
	Height = soon("Height", 44) :: number,
	Tail = soon("Tail", 16) :: number,
	ZIndex = soon("ZIndex", 60) :: number,
	Fill = soon("Fill", ColorSequence.new(Color3.fromRGB(43, 36, 73), Color3.fromRGB(17, 13, 34))) :: ColorSequence,
	TailColor = soon("TailColor", Color3.fromRGB(17, 13, 34)) :: Color3,
	Ink = soon("Ink", Color3.fromRGB(10, 7, 18)) :: Color3,
	TextColor = soon("TextColor", Color3.fromRGB(255, 226, 64)) :: Color3,
}

local FONT = Font.new("rbxasset://fonts/families/FredokaOne.json")
local DESIGN_HEIGHT = 1080
local ROLL_RISE_SMALL, ROLL_RISE, ROLL_SMALL = 20, 22, 40 -- design px: a count's label (<= 40 tall) rolls 20, a button's 22
local GAIN_IN, GAIN_OUT = 6, 0.6 -- "+N" is in by 1/6 of its time, fades out over its last 40 %

local function ease(spec: any, u: number): number
	return InventoryMotion.ease(spec, u)
end

local function outCubic(u: number): number
	local v = math.clamp(u, 0, 1)
	return 1 - (1 - v) ^ 3
end

local function commas(n: number): string
	local whole = math.floor(math.abs(n) + 0.5)
	local text = string.reverse((string.gsub(string.reverse(tostring(whole)), "(%d%d%d)", "%1,")))
	if string.sub(text, 1, 1) == "," then
		text = string.sub(text, 2)
	end
	return if n < 0 then "-" .. text else text
end
InventoryFx.commas = commas

local function isImage(object: Instance): boolean
	return object:IsA("ImageLabel") or object:IsA("ImageButton")
end

local function hasLayout(container: Instance): boolean
	for _, child in container:GetChildren() do
		if child:IsA("UIGridStyleLayout") then
			return true
		end
	end
	return false
end

-- a value read mid-fade is ignored (these parts are drawn solid): under 0.5 it is the look, else 0
local function restAlpha(value: number): number
	return if value < 0.5 then value else 0
end

-- The "Soon!" bubble `t` s after the press (nil once gone): the lobby's landing (the kit's Dot at x2.4 pace), dry.
function InventoryFx.soonPose(t: number): (number?, number?)
	local done = SOON.Hold + InkSplat.dryEnd() * SOON.DryScale / InkSplat.TimeScale
	if t < 0 or t >= done then
		return nil, nil
	end
	local land = InkSplat.land(t * InkSplat.TimeScale / SOON.LandScale, InkSplat.Presets.Dot, 1)
	local scale, alpha = land.Scale, land.Alpha
	if t > SOON.Hold then
		local dry = InkSplat.dry((t - SOON.Hold) * InkSplat.TimeScale / SOON.DryScale)
		scale *= dry.Scale
		alpha *= dry.Alpha
	end
	return scale, alpha
end

function InventoryFx.soonEnd(): number
	return SOON.Hold + InkSplat.dryEnd() * SOON.DryScale / InkSplat.TimeScale
end

-- The button's extra rotation (degrees) `t` s after a "Soon!" press.
function InventoryFx.soonShake(t: number): number
	if t <= 0 or t >= SOON.ShakeTime then
		return 0
	end
	return SOON.ShakeDegrees * (1 - t / SOON.ShakeTime) * math.sin(2 * math.pi * SOON.ShakeHz * t)
end

-- E5's shake (MinimalKit K9's shape on T.Deny): design px on X, `t` s after the refusal.
function InventoryFx.denyShake(t: number): number
	local spec = T.Deny
	if t <= 0 or t >= spec.Time then
		return 0
	end
	local p = t / spec.Time
	return spec.Px * math.sin(p * math.pi * 2 * spec.Swings) * (1 - p)
end

------------------------------------------------------------------------------------------------------- state
type Posed = { Target: GuiObject, Scale: UIScale?, BaseSize: UDim2? }

type BumpState = { Posed: Posed, Starts: { number }, Peak: number, Time: number }

type DenyState = {
	Target: GuiObject,
	Start: number,
	Base: UDim2,
	Last: UDim2,
	Px: number,
	Art: GuiObject?,
	ArtColor: Color3?,
}

type Stroke = { Stroke: UIStroke, Base: number }

type RollState = {
	Label: TextLabel,
	Clip: Frame,
	Old: TextLabel,
	New: TextLabel,
	OldStrokes: { Stroke },
	NewStrokes: { Stroke },
	Start: number,
	Rise: number, -- share of the label's height
	Base: number,
	Shown: boolean,
}

type CountState = { Label: TextLabel, From: number, To: number, Start: number, Format: (number) -> string, Shown: number }

type GainState = {
	Label: TextLabel,
	Start: number,
	Base: UDim2,
	Px: number,
	Alpha: number,
	Strokes: { Stroke },
}

type SpinState = {
	Spinner: GuiObject,
	On: boolean,
	Switched: number, -- when it last turned on / off
	From: number, -- its wait (0 hidden .. 1 spinning) at that moment
	Wait: number,
	Base: number,
	Rotation: number,
	Label: TextLabel?,
	LabelBase: number,
	Strokes: { Stroke },
}

type SoonState = {
	Button: GuiObject,
	Start: number,
	Shake: boolean,
	BaseRotation: number,
	Holder: Frame,
	Scale: UIScale,
	Pill: Frame,
	Tail: Frame,
	Text: TextLabel,
	Strokes: { UIStroke },
	Layer: GuiObject,
	Width: number, -- design px
	Side: string,
}

local Fx = {}
Fx.__index = Fx

type FxFields = {
	_layer: GuiObject?,
	_pixel: (() -> number)?,
	_format: (number) -> string,
	_t: number,
	_bumps: { [GuiObject]: BumpState },
	_denies: { [GuiObject]: DenyState },
	_rolls: { [TextLabel]: RollState },
	_counts: { [TextLabel]: CountState },
	_gains: { [TextLabel]: GainState },
	_spins: { [GuiObject]: SpinState },
	_soons: { [GuiObject]: SoonState },
	_destroyed: boolean,
}

export type Fx = typeof(setmetatable({} :: FxFields, Fx))

function InventoryFx.new(opts: Options?): Fx
	local o: Options = opts or {}
	local fields: FxFields = {
		_layer = o.Layer,
		_pixel = o.Pixel,
		_format = o.Format or commas,
		_t = 0,
		_bumps = {},
		_denies = {},
		_rolls = {},
		_counts = {},
		_gains = {},
		_spins = {},
		_soons = {},
		_destroyed = false,
	}
	return setmetatable(fields, Fx)
end

------------------------------------------------------------------------------------------------------- helpers
function Fx._pixelFor(self: Fx, target: GuiObject?): number
	local source = self._pixel
	if source ~= nil then
		local ok, value = pcall(source)
		if ok and type(value) == "number" and value > 0 then
			return value
		end
	end
	local layer = self._layer
	if layer ~= nil then
		local design = layer:GetAttribute("DesignHeight")
		local height = if type(design) == "number" and design > 0 then design else DESIGN_HEIGHT
		if layer.AbsoluteSize.Y > 0 then
			return layer.AbsoluteSize.Y / height
		end
	end
	if target ~= nil then
		local gui = target:FindFirstAncestorWhichIsA("LayerCollector")
		if gui ~= nil and gui:IsA("GuiBase2d") and gui.AbsoluteSize.Y > 0 then
			return gui.AbsoluteSize.Y / DESIGN_HEIGHT
		end
	end
	return 1
end

local function strokesOf(object: Instance): { Stroke }
	local list: { Stroke } = {}
	for _, child in object:GetChildren() do
		if child:IsA("UIStroke") then
			table.insert(list, { Stroke = child, Base = restAlpha(child.Transparency) })
		end
	end
	return list
end

local function showStrokes(list: { Stroke }, alpha: number)
	for _, item in list do
		item.Stroke.Transparency = item.Base + (1 - item.Base) * (1 - alpha)
	end
end

local function bumpPosed(target: GuiObject): Posed
	local mine = target:FindFirstChild(InventoryFx.ScaleName)
	if mine ~= nil and mine:IsA("UIScale") then
		return { Target = target, Scale = mine, BaseSize = nil }
	end
	if target:FindFirstChildWhichIsA("UIScale") ~= nil then
		return { Target = target, Scale = nil, BaseSize = target.Size }
	end
	local scale = Instance.new("UIScale")
	scale.Name = InventoryFx.ScaleName
	scale.Archivable = false
	scale.Parent = target
	return { Target = target, Scale = scale, BaseSize = nil }
end

local function poseBump(item: Posed, scale: number)
	local own = item.Scale
	local base = item.BaseSize
	if own ~= nil then
		own.Scale = scale
	elseif base ~= nil then
		item.Target.Size = UDim2.new(base.X.Scale * scale, base.X.Offset * scale, base.Y.Scale * scale, base.Y.Offset * scale)
	end
end

local function unposeBump(item: Posed)
	local own = item.Scale
	local base = item.BaseSize
	if own ~= nil then
		own:Destroy()
	elseif base ~= nil then
		item.Target.Size = base
	end
end

-- the label a roll / spin works on: the object itself, or its child "Label"
local function labelOf(holder: Instance): TextLabel?
	if holder:IsA("TextLabel") then
		return holder
	end
	local child = holder:FindFirstChild("Label")
	if child ~= nil and child:IsA("TextLabel") then
		return child
	end
	return holder:FindFirstChildWhichIsA("TextLabel")
end

------------------------------------------------------------------------------------------------------- E3 bump
function Fx._bump(self: Fx, obj: GuiObject, peak: number, time: number, starts: { number })
	local state = self._bumps[obj]
	if state == nil then
		state = { Posed = bumpPosed(obj), Starts = starts, Peak = peak, Time = time }
		self._bumps[obj] = state
	else
		state.Starts, state.Peak, state.Time = starts, peak, time
	end
	poseBump((state :: BumpState).Posed, 1)
end

-- E3: 1 -> peak -> 1 over `time` (the preview's popIt: sin(pi q), q = Quad Out); a new bump restarts it.
function Fx.Bump(self: Fx, obj: GuiObject, peak: number?, time: number?)
	if self._destroyed or typeof(obj) ~= "Instance" or not obj:IsA("GuiObject") then
		return
	end
	self:_bump(obj, peak or T.Pop.Peak or 1.08, math.max(time or T.Pop.Time, 1e-3), { self._t })
end

------------------------------------------------------------------------------------------------------- E5 deny
-- E5: a refused open / use: the target shakes on X and its art flicks grey (header). A new deny restarts it.
function Fx.Deny(self: Fx, target: GuiObject)
	if self._destroyed or typeof(target) ~= "Instance" or not target:IsA("GuiObject") then
		return
	end
	local old = self._denies[target]
	local art: GuiObject? = nil
	local found = target:FindFirstChild("Art")
	if found ~= nil and found:IsA("GuiObject") and isImage(found) then
		art = found
	elseif isImage(target) then
		art = target
	end
	local base = target.Position
	local artColor: Color3? = if art ~= nil then (art :: any).ImageColor3 else nil
	if old ~= nil then
		base = old.Base -- mid-shake: keep the rest position and colour it started from
		artColor = old.ArtColor
	end
	local state: DenyState = {
		Target = target,
		Start = self._t,
		Base = base,
		Last = target.Position,
		Px = self:_pixelFor(target),
		Art = art,
		ArtColor = artColor,
	}
	self._denies[target] = state
	self:_stepDeny(state, self._t)
end

function Fx._stepDeny(self: Fx, state: DenyState, t: number): boolean
	local target = state.Target
	if target.Parent == nil then
		return true
	end
	local age = t - state.Start
	if target.Position ~= state.Last then
		state.Base = target.Position -- the screen moved it meanwhile: shake round its new place
	end
	local spec = T.Deny
	local done = age >= math.max(spec.Time, spec.Flick)
	local dx = if done then 0 else InventoryFx.denyShake(age) * state.Px
	-- in the parent's scale units, so a UIScale above it can't scale the shake twice
	local parent = target.Parent
	local width = if parent ~= nil and parent:IsA("GuiBase2d") then parent.AbsoluteSize.X else 0
	target.Position = state.Base + (if width > 0 then UDim2.fromScale(dx / width, 0) else UDim2.fromOffset(dx, 0))
	state.Last = target.Position
	local art, color = state.Art, state.ArtColor
	if art ~= nil and color ~= nil then
		local w = if done then 0 else 1 - ease({ Style = "Quad", Dir = "Out" }, math.clamp(age / spec.Flick, 0, 1))
		local image: any = art
		image.ImageColor3 = (color :: Color3):Lerp(C.Deny, w)
	end
	return done
end

------------------------------------------------------------------------------------------------------- E6 roll
-- E6: the label's number rolls: the old text slides up and out, the new one in (header).
function Fx.Roll(self: Fx, holder: GuiObject, fromText: string, toText: string, opts: RollOptions?)
	if self._destroyed or typeof(holder) ~= "Instance" then
		return
	end
	local label = labelOf(holder)
	if label == nil then
		return
	end
	local running = self._rolls[label]
	if running ~= nil then
		self:_endRoll(running)
	end
	local parent = label.Parent
	local size = label.AbsoluteSize
	label.Text = toText
	if parent == nil or hasLayout(parent) or size.Y <= 0 or fromText == toText then
		return -- nothing to roll in (no room, or an auto-layout would move it): the text simply changes
	end
	local px = self:_pixelFor(label)
	local rise = (opts ~= nil and opts.Rise) or (if size.Y / px <= ROLL_SMALL then ROLL_RISE_SMALL else ROLL_RISE)
	local clip = Instance.new("Frame")
	clip.Name = InventoryFx.RollName
	clip.Archivable = false
	clip.BackgroundTransparency = 1
	clip.BorderSizePixel = 0
	clip.ClipsDescendants = true
	clip.AnchorPoint = label.AnchorPoint
	clip.Position = label.Position
	clip.Size = label.Size
	clip.Rotation = label.Rotation
	clip.ZIndex = label.ZIndex
	clip.LayoutOrder = label.LayoutOrder
	clip.Active = false
	clip.Selectable = false
	local function copy(text: string, name: string): TextLabel
		local archivable = label.Archivable
		label.Archivable = true -- a runtime label (non-archivable) would clone to nil
		local made = label:Clone()
		label.Archivable = archivable
		made.Name = name
		made.Archivable = false
		for _, child in made:GetChildren() do
			if child:IsA("UIScale") or child:IsA("UISizeConstraint") or child:IsA("UIAspectRatioConstraint") then
				child:Destroy()
			end
		end
		made.Text = text
		made.Visible = true
		made.AnchorPoint = Vector2.new(0.5, 0.5)
		made.Position = UDim2.fromScale(0.5, 0.5)
		made.Size = UDim2.fromScale(1, 1)
		made.Rotation = 0
		made.Parent = clip
		return made
	end
	local base = restAlpha(label.TextTransparency)
	local old = copy(fromText, "Old")
	local new = copy(toText, "New")
	clip.Parent = parent
	local state: RollState = {
		Label = label,
		Clip = clip,
		Old = old,
		New = new,
		OldStrokes = strokesOf(old),
		NewStrokes = strokesOf(new),
		Start = self._t,
		Rise = math.clamp(rise * px / size.Y, 0, 1.5),
		Base = base,
		Shown = label.Visible,
	}
	label.Visible = false
	self._rolls[label] = state
	self:_stepRoll(state, self._t)
end

function Fx._endRoll(self: Fx, state: RollState)
	if self._rolls[state.Label] == state then
		self._rolls[state.Label] = nil
	end
	state.Clip:Destroy()
	if state.Label.Parent ~= nil then
		state.Label.Visible = state.Shown
	end
end

function Fx._stepRoll(self: Fx, state: RollState, t: number): boolean
	if state.Label.Parent == nil or state.Clip.Parent == nil then
		return true
	end
	local age = t - state.Start
	local spec = T.Arrive.Roll
	if age >= math.max(T.Arrive.RollSwap, spec.Time) then
		return true
	end
	local u = ease(spec, age / spec.Time)
	local r, base = state.Rise, state.Base
	state.Old.Position = UDim2.fromScale(0.5, 0.5 - r * u)
	state.New.Position = UDim2.fromScale(0.5, 0.5 + r * (1 - u))
	state.Old.TextTransparency = base + (1 - base) * u
	state.New.TextTransparency = base + (1 - base) * (1 - u)
	showStrokes(state.OldStrokes, 1 - u)
	showStrokes(state.NewStrokes, u)
	return false
end

------------------------------------------------------------------------------------------------------- E7 coins
-- E7: the label counts from -> to (0.60 Cubic Out) and bumps twice with its icon (header).
function Fx.CountUp(self: Fx, label: TextLabel, from: number, to: number, opts: CountOptions?)
	if self._destroyed or typeof(label) ~= "Instance" or not label:IsA("TextLabel") then
		return
	end
	local o: CountOptions = opts or {}
	local format = o.Format or self._format
	local running = self._counts[label]
	local start = if running ~= nil then running.Shown else from
	local state: CountState = { Label = label, From = start, To = to, Start = self._t, Format = format, Shown = start }
	self._counts[label] = state
	label.Text = format(start)
	local spec = T.Coins.IconBump :: any
	local starts = { self._t, self._t + (spec.Again or 0.45) }
	if o.Bump ~= false then
		self:_bump(label, T.Coins.NumberBump, spec.Time, starts)
	end
	local icon = o.Icon
	if icon ~= nil and typeof(icon) == "Instance" and icon:IsA("GuiObject") then
		self:_bump(icon, spec.Peak or 1.18, spec.Time, table.clone(starts))
	end
end

function Fx._stepCount(self: Fx, state: CountState, t: number): boolean
	local label = state.Label
	if label.Parent == nil then
		return true
	end
	local spec = T.Coins.CountUp
	local age = t - state.Start
	local u = ease(spec, age / spec.Time)
	local value = math.floor(state.From + (state.To - state.From) * u + 0.5)
	if age >= spec.Time then
		value = state.To
	end
	state.Shown = value
	label.Text = state.Format(value)
	return age >= spec.Time
end

-- E7: the "+N" label shows `text`, rises 22 design px over 0.9 s and hides again (header).
function Fx.Gain(self: Fx, label: TextLabel, text: string)
	if self._destroyed or typeof(label) ~= "Instance" or not label:IsA("TextLabel") then
		return
	end
	local running = self._gains[label]
	if running ~= nil then
		self:_endGain(running)
	end
	label.Text = text
	label.Visible = true
	local state: GainState = {
		Label = label,
		Start = self._t,
		Base = label.Position,
		Px = self:_pixelFor(label),
		Alpha = restAlpha(label.TextTransparency),
		Strokes = strokesOf(label),
	}
	self._gains[label] = state
	self:_stepGain(state, self._t)
end

function Fx._endGain(self: Fx, state: GainState)
	if self._gains[state.Label] == state then
		self._gains[state.Label] = nil
	end
	local label = state.Label
	if label.Parent ~= nil then
		label.Position = state.Base
		label.TextTransparency = state.Alpha
		showStrokes(state.Strokes, 1)
		label.Visible = false
	end
end

function Fx._stepGain(self: Fx, state: GainState, t: number): boolean
	local label = state.Label
	if label.Parent == nil then
		return true
	end
	local spec = T.Coins.Gain :: any
	local p = (t - state.Start) / spec.Time
	if p >= 1 then
		return true
	end
	local alpha = if p > 0 then math.min(1, p * GAIN_IN) * (1 - math.max(0, (p - GAIN_OUT) / (1 - GAIN_OUT))) else 0
	local rise = (spec.Rise or 22) * state.Px * outCubic(p)
	local parent = label.Parent
	local height = if parent ~= nil and parent:IsA("GuiBase2d") then parent.AbsoluteSize.Y else 0
	label.Position = state.Base - (if height > 0 then UDim2.fromScale(0, rise / height) else UDim2.fromOffset(0, rise))
	label.TextTransparency = state.Alpha + (1 - state.Alpha) * (1 - alpha)
	showStrokes(state.Strokes, alpha)
	return false
end

------------------------------------------------------------------------------------------------------- E11 spinner
-- E11: the pressed amount's spinner turns while the server answers; its label gives way (header).
function Fx.Spin(self: Fx, spinner: GuiObject, on: boolean, opts: SpinOptions?)
	if self._destroyed or typeof(spinner) ~= "Instance" or not spinner:IsA("GuiObject") then
		return
	end
	local state = self._spins[spinner]
	if state == nil then
		if not on then
			spinner.Visible = false
			return
		end
		local label: TextLabel? = nil
		local wanted: any = if opts ~= nil then opts.Label else nil
		if typeof(wanted) == "Instance" and wanted:IsA("TextLabel") then
			label = wanted
		elseif wanted ~= false and spinner.Parent ~= nil then
			local sibling = (spinner.Parent :: Instance):FindFirstChild("Label")
			if sibling ~= nil and sibling:IsA("TextLabel") then
				label = sibling
			end
		end
		local made: SpinState = {
			Spinner = spinner,
			On = true,
			Switched = self._t,
			From = 0,
			Wait = 0,
			Base = if isImage(spinner) then restAlpha((spinner :: any).ImageTransparency) else 0,
			Rotation = spinner.Rotation,
			Label = label,
			LabelBase = if label ~= nil then restAlpha(label.TextTransparency) else 0,
			Strokes = if label ~= nil then strokesOf(label) else {},
		}
		self._spins[spinner] = made
		self:_stepSpin(made, self._t)
		return
	end
	local item = state :: SpinState
	if item.On == on then
		return
	end
	item.On = on
	item.Switched = self._t
	item.From = item.Wait
end

function Fx._stepSpin(self: Fx, state: SpinState, t: number): boolean
	local spinner = state.Spinner
	if spinner.Parent == nil then
		return true
	end
	local spec = T.OpenN.SpinnerIn
	local age = t - state.Switched - (if state.On then spec.Delay or 0 else 0)
	local u = ease(spec, math.clamp(age / spec.Time, 0, 1))
	local goal = if state.On then 1 else 0
	local wait = state.From + (goal - state.From) * u
	state.Wait = wait
	if not state.On and u >= 1 then
		self:_endSpin(state)
		return true
	end
	spinner.Visible = wait > 0.001
	if isImage(spinner) then
		(spinner :: any).ImageTransparency = state.Base + (1 - state.Base) * (1 - wait)
	end
	spinner.Rotation = state.Rotation + (t * T.OpenN.SpinRate) % 360
	local label = state.Label
	if label ~= nil and label.Parent ~= nil then
		label.TextTransparency = state.LabelBase + (1 - state.LabelBase) * wait
		showStrokes(state.Strokes, 1 - wait)
	end
	return false
end

function Fx._endSpin(self: Fx, state: SpinState)
	if self._spins[state.Spinner] == state then
		self._spins[state.Spinner] = nil
	end
	local spinner = state.Spinner
	if spinner.Parent ~= nil then
		spinner.Visible = false
		spinner.Rotation = state.Rotation
		if isImage(spinner) then
			(spinner :: any).ImageTransparency = state.Base
		end
	end
	local label = state.Label
	if label ~= nil and label.Parent ~= nil then
		label.TextTransparency = state.LabelBase
		showStrokes(state.Strokes, 1)
	end
end

------------------------------------------------------------------------------------------------------- "Soon!"
local function textWidth(text: string): number
	local ok, size = pcall(function(): Vector2
		return TextService:GetTextSize(text, SOON.TextSize, Enum.Font.FredokaOne, Vector2.new(1000, 200))
	end)
	return if ok then size.X else #text * SOON.TextSize * 0.62
end

-- the lobby's bubble (SoonBubble's build): a dark pill with a gradient, a tail, yellow FredokaOne, ink strokes. Sized
-- in scale units throughout (a UIScale above the layer can't scale it twice); the text is scaled to its 26 px box.
local function buildBubble(layer: Instance, text: string, width: number): (Frame, UIScale, Frame, Frame, TextLabel, { UIStroke })
	local holder = Instance.new("Frame")
	holder.Name = InventoryFx.BubbleName
	holder.Archivable = false
	holder.AnchorPoint = Vector2.new(0.5, 0.5)
	holder.BackgroundTransparency = 1
	holder.BorderSizePixel = 0
	holder.Active = false
	holder.Selectable = false
	holder.ZIndex = SOON.ZIndex
	local scale = Instance.new("UIScale")
	scale.Parent = holder
	local tail = Instance.new("Frame")
	tail.Name = "Tail"
	tail.AnchorPoint = Vector2.new(0.5, 0.5)
	tail.Rotation = 45
	tail.BorderSizePixel = 0
	tail.BackgroundColor3 = SOON.TailColor
	tail.ZIndex = SOON.ZIndex
	tail.Parent = holder
	local pill = Instance.new("Frame")
	pill.Name = "Pill"
	pill.AnchorPoint = Vector2.new(0.5, 0.5)
	pill.Position = UDim2.fromScale(0.5, 0.5)
	pill.Size = UDim2.fromScale(1, 1)
	pill.BorderSizePixel = 0
	pill.BackgroundColor3 = Color3.new(1, 1, 1)
	pill.ZIndex = SOON.ZIndex + 1
	pill.Parent = holder
	local gradient = Instance.new("UIGradient")
	gradient.Color = SOON.Fill
	gradient.Rotation = 90
	gradient.Parent = pill
	local corner = Instance.new("UICorner")
	corner.CornerRadius = UDim.new(0.45, 0)
	corner.Parent = pill
	local label = Instance.new("TextLabel")
	label.Name = "Text"
	label.AnchorPoint = Vector2.new(0.5, 0.5)
	label.Position = UDim2.fromScale(0.5, 0.47)
	label.Size = UDim2.fromScale(math.clamp(1 - 2 * SOON.PadX / math.max(width, 1), 0.2, 1), (SOON.TextSize + 1) / SOON.Height)
	label.BackgroundTransparency = 1
	label.FontFace = FONT
	label.Text = text
	label.TextColor3 = SOON.TextColor
	label.TextWrapped = false
	label.TextScaled = true
	label.ZIndex = SOON.ZIndex + 2
	label.Parent = holder
	local strokes: { UIStroke } = {}
	for _, target in { pill, tail } :: { GuiObject } do
		local stroke = Instance.new("UIStroke")
		stroke.Color = SOON.Ink
		stroke.ApplyStrokeMode = Enum.ApplyStrokeMode.Border
		stroke.Parent = target
		table.insert(strokes, stroke)
	end
	local textStroke = Instance.new("UIStroke")
	textStroke.Color = SOON.Ink
	textStroke.Parent = label
	table.insert(strokes, textStroke)
	holder.Parent = layer
	return holder, scale, pill, tail, label, strokes
end

-- "+" / SHOP: shake + a "Soon!" ink bubble (header).
function Fx.Soon(self: Fx, button: GuiObject, opts: SoonOptions?)
	if self._destroyed or typeof(button) ~= "Instance" or not button:IsA("GuiObject") or button.Parent == nil then
		return
	end
	local o: SoonOptions = opts or {}
	local layer: GuiObject? = self._layer
	if layer == nil then
		local gui = button:FindFirstAncestorWhichIsA("LayerCollector")
		if gui ~= nil then
			layer = gui :: any
		end
	end
	if layer == nil then
		return
	end
	local old = self._soons[button]
	local baseRotation = if old ~= nil then old.BaseRotation else button.Rotation
	if old ~= nil then
		self:_endSoon(old)
	end
	local text = o.Text or SOON.Text
	local side = o.Side
	if side ~= "Above" and side ~= "Below" and side ~= "Right" and side ~= "Left" then
		local top = button.AbsolutePosition.Y - (layer :: GuiObject).AbsolutePosition.Y
		local height = math.max((layer :: GuiObject).AbsoluteSize.Y, 1)
		side = if top < InventoryFx.TopShare * height then "Below" else "Above"
	end
	local width = textWidth(text) + SOON.PadX * 2
	local holder, scale, pill, tail, label, strokes = buildBubble(layer :: Instance, text, width)
	local state: SoonState = {
		Button = button,
		Start = self._t,
		Shake = o.Shake ~= false,
		BaseRotation = baseRotation,
		Holder = holder,
		Scale = scale,
		Pill = pill,
		Tail = tail,
		Text = label,
		Strokes = strokes,
		Layer = layer :: GuiObject,
		Width = width,
		Side = side :: string,
	}
	self._soons[button] = state
	self:_stepSoon(state, self._t)
end

function Fx._endSoon(self: Fx, state: SoonState)
	if self._soons[state.Button] == state then
		self._soons[state.Button] = nil
	end
	if state.Shake and state.Button.Parent ~= nil then
		state.Button.Rotation = state.BaseRotation
	end
	state.Holder:Destroy()
end

function Fx._stepSoon(self: Fx, state: SoonState, t: number): boolean
	local button = state.Button
	if button.Parent == nil or state.Holder.Parent == nil then
		return true
	end
	local age = t - state.Start
	if state.Shake then
		button.Rotation = state.BaseRotation + InventoryFx.soonShake(age)
	end
	local scale, alpha = InventoryFx.soonPose(age)
	if scale == nil or alpha == nil then
		return true
	end
	local layer = state.Layer
	local area = layer.AbsoluteSize
	if area.X <= 0 or area.Y <= 0 then
		return false -- not drawn yet: it waits (its clock still runs)
	end
	local px = self:_pixelFor(button)
	local w, h, tail = state.Width * px, SOON.Height * px, SOON.Tail * px
	local origin = layer.AbsolutePosition
	local corner = button.AbsolutePosition - origin
	local box = button.AbsoluteSize
	local size = math.max(scale, 0.001)
	local x, y = 0, 0
	local side = state.Side
	if side == "Right" or side == "Left" then
		local tipX = if side == "Right" then corner.X + box.X + SOON.Rise * px else corner.X - SOON.Rise * px
		local push = (w / 2 + tail * 0.5) * scale
		x = if side == "Right" then tipX + push else tipX - push
		y = corner.Y + box.Y / 2
		state.Tail.Position = UDim2.fromScale(if side == "Right" then 0.15 * tail / w else 1 - 0.15 * tail / w, 0.5)
	else
		x = corner.X + box.X / 2
		local lift = (h / 2 + tail * 0.5) * scale
		local shift = 0
		-- keep it on screen (an edge-pinned bar on a wide screen): the pill slides, the tail still points at the button
		local gui = button:FindFirstAncestorWhichIsA("LayerCollector")
		if gui ~= nil and gui:IsA("GuiBase2d") and gui.AbsoluteSize.X > 0 then
			local left = gui.AbsolutePosition.X - origin.X + 4
			local right = left + gui.AbsoluteSize.X - 8
			local half = w * scale / 2
			if x - half < left then
				shift = left - (x - half)
			elseif x + half > right then
				shift = right - (x + half)
			end
			shift = math.clamp(shift, -(w / 2 - tail) * scale, (w / 2 - tail) * scale)
		end
		local tipU = 0.5 - shift / (size * w)
		if side == "Below" then
			y = corner.Y + box.Y + SOON.Rise * px + lift
			state.Tail.Position = UDim2.fromScale(tipU, 0.15 * tail / h)
		else
			y = corner.Y - SOON.Rise * px - lift
			state.Tail.Position = UDim2.fromScale(tipU, 1 - 0.15 * tail / h)
		end
		x += shift
	end
	-- scale units of the layer (true screen px in, so a UIScale above it can't scale the bubble twice)
	state.Holder.Size = UDim2.fromScale(w / area.X, h / area.Y)
	state.Holder.Position = UDim2.fromScale(x / area.X, y / area.Y)
	state.Scale.Scale = size
	state.Tail.Size = UDim2.fromScale(tail / w, tail / h)
	local fade = 1 - alpha
	state.Pill.BackgroundTransparency = fade
	state.Tail.BackgroundTransparency = fade
	state.Text.TextTransparency = fade
	for index, stroke in state.Strokes do
		stroke.Thickness = (if index == 3 then 2.5 else 3) * px
		stroke.Transparency = fade
	end
	return false
end

------------------------------------------------------------------------------------------------------- stepping
function Fx._stepBumps(self: Fx, t: number)
	local done: { GuiObject } = {}
	for obj, state in self._bumps do
		if obj.Parent == nil then
			table.insert(done, obj)
			continue
		end
		local scale = 1
		local live = false
		for _, start in state.Starts do
			local age = t - start
			if age < state.Time then
				live = true
				if age >= 0 then
					scale = 1 + (state.Peak - 1) * InventoryMotion.bump(ease({ Style = "Quad", Dir = "Out" }, age / state.Time))
				end
			end
		end
		if not live then
			table.insert(done, obj)
			continue
		end
		poseBump(state.Posed, scale)
	end
	for _, obj in done do
		local state = self._bumps[obj]
		self._bumps[obj] = nil
		if state ~= nil and obj.Parent ~= nil then
			unposeBump(state.Posed)
		end
	end
end

-- Moves every effect `dt` seconds on; returns whether anything is still live (false at once when nothing is).
function Fx.Step(self: Fx, dt: number?): boolean
	if self._destroyed or not self:IsBusy() then
		return false
	end
	self._t += math.max(dt or 0, 0)
	local t = self._t
	self:_stepBumps(t)
	for target, state in self._denies do
		if self:_stepDeny(state, t) then
			self._denies[target] = nil
		end
	end
	local rolls: { RollState } = {}
	for _, state in self._rolls do
		if self:_stepRoll(state, t) then
			table.insert(rolls, state)
		end
	end
	for _, state in rolls do
		self:_endRoll(state)
	end
	for label, state in self._counts do
		if self:_stepCount(state, t) then
			self._counts[label] = nil
		end
	end
	local gains: { GainState } = {}
	for _, state in self._gains do
		if self:_stepGain(state, t) then
			table.insert(gains, state)
		end
	end
	for _, state in gains do
		self:_endGain(state)
	end
	local spins: { SpinState } = {}
	for _, state in self._spins do
		if self:_stepSpin(state, t) then
			table.insert(spins, state)
		end
	end
	for _, state in spins do
		if self._spins[state.Spinner] == state then
			self:_endSpin(state)
		end
	end
	local soons: { SoonState } = {}
	for _, state in self._soons do
		if self:_stepSoon(state, t) then
			table.insert(soons, state)
		end
	end
	for _, state in soons do
		self:_endSoon(state)
	end
	return self:IsBusy()
end

function Fx.IsBusy(self: Fx): boolean
	return next(self._bumps) ~= nil
		or next(self._denies) ~= nil
		or next(self._rolls) ~= nil
		or next(self._counts) ~= nil
		or next(self._gains) ~= nil
		or next(self._spins) ~= nil
		or next(self._soons) ~= nil
end

function Fx.Count(self: Fx): number
	local count = 0
	for _, list in { self._bumps, self._denies, self._rolls, self._counts, self._gains, self._spins, self._soons } :: { any } do
		for _ in list do
			count += 1
		end
	end
	return count
end

function Fx.Inspect(self: Fx): { [string]: any }
	local function size(list: any): number
		local n = 0
		for _ in list do
			n += 1
		end
		return n
	end
	local spinning = 0
	for _, state in self._spins do
		if state.On then
			spinning += 1
		end
	end
	return {
		Clock = self._t,
		Bumps = size(self._bumps),
		Denies = size(self._denies),
		Rolls = size(self._rolls),
		Counts = size(self._counts),
		Gains = size(self._gains),
		Spins = spinning,
		Soons = size(self._soons),
		Busy = self:IsBusy(),
	}
end

-- Ends every effect now: everything put back at rest (counts show their final number, spinners hide).
function Fx.Clear(self: Fx)
	for obj, state in self._bumps do
		if obj.Parent ~= nil then
			unposeBump(state.Posed)
		end
	end
	table.clear(self._bumps)
	for target, state in self._denies do
		if target.Parent ~= nil then
			if target.Position == state.Last then
				target.Position = state.Base
			end
			local art, color = state.Art, state.ArtColor
			if art ~= nil and color ~= nil then
				(art :: any).ImageColor3 = color
			end
		end
	end
	table.clear(self._denies)
	local rolls: { RollState } = {}
	for _, state in self._rolls do
		table.insert(rolls, state)
	end
	for _, state in rolls do
		self:_endRoll(state)
	end
	for label, state in self._counts do
		if label.Parent ~= nil then
			label.Text = state.Format(state.To)
		end
	end
	table.clear(self._counts)
	local gains: { GainState } = {}
	for _, state in self._gains do
		table.insert(gains, state)
	end
	for _, state in gains do
		self:_endGain(state)
	end
	local spins: { SpinState } = {}
	for _, state in self._spins do
		table.insert(spins, state)
	end
	for _, state in spins do
		self:_endSpin(state)
	end
	local soons: { SoonState } = {}
	for _, state in self._soons do
		table.insert(soons, state)
	end
	for _, state in soons do
		self:_endSoon(state)
	end
end

function Fx.Destroy(self: Fx)
	if self._destroyed then
		return
	end
	self:Clear()
	self._destroyed = true
end

InventoryFx.Fx = Fx

return InventoryFx
